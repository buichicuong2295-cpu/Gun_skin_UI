import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {WebSocket} from 'ws';
import {EventEmitter} from 'node:events';
import {Game} from '../src/game.js';
import {Store,CATALOG} from '../src/store.js';
import {Writer,Reader,requestFrame,ProtoCodec} from '../src/codec.js';
import {createServer} from '../src/server.js';
import {PLAYTEST_ITEMS} from '../src/playtest_items.js';
import {DatabaseSync} from 'node:sqlite';

const schema=JSON.parse(readFileSync(new URL('../protocol/proto_schema.json',import.meta.url)));
function request(id,payload=Buffer.alloc(0)){const body=new Writer().byte(1).short(id).bytes(payload).build(),h=Buffer.alloc(3);h[0]=0x90;h.writeUInt16BE(body.length,1);return Buffer.concat([h,body]);}
function unpack(data){const b=Buffer.from(data),offset=(b[0]&8)?5:3;return {id:b.readUInt16BE(offset+1),r:new Reader(b.subarray(offset+4))};}
function next(ws,id){return new Promise((resolve,reject)=>{const timer=setTimeout(()=>{ws.off('message',handler);reject(Error('Missing reply '+id));},2500);function handler(data){const p=unpack(data);if(p.id!==id)return;clearTimeout(timer);ws.off('message',handler);resolve(p.r);}ws.on('message',handler);});}
async function send(ws,id,payload=Buffer.alloc(0),reply=id){const pending=next(ws,reply);ws.send(request(id,payload));return pending;}
async function open(base,cookie){const ws=new WebSocket(base.replace('http','ws')+'/prototype-socket',{headers:{Cookie:cookie,Origin:base}});await new Promise((resolve,reject)=>{ws.once('open',resolve);ws.once('error',reject);});return ws;}

test('wallet transactions and permanent purchases survive restart; invalid spends do not modify data',()=>{
  const dir=mkdtempSync(join(tmpdir(),'ica-qa-store-')),file=join(dir,'qa.sqlite');let store=new Store(file);const g=store.resolve();
  store.buy(g.player.id,CATALOG[0].id);store.buy(g.player.id,CATALOG[0].id);
  assert.equal(store.get(g.player.id).gold,90000);assert.equal(store.get(g.player.id).inventory[CATALOG[0].id],1);
  assert.throws(()=>store.equip(g.player.id,[123456]));assert.throws(()=>store.mutate(g.player.id,p=>p.gold=-1));
  store.close();store=new Store(file);assert.equal(store.lookup(g.token).gold,90000);assert.equal(store.lookup(g.token).inventory[CATALOG[0].id],1);
  assert.equal(store.lookup('sso:admin@vng.com.vn'),null);assert.equal(store.lookup('a'.repeat(64)),null);store.close();rmSync(dir,{recursive:true,force:true});
});
test('wire codec preserves actual fire fields and rejects malformed/encrypted frames',()=>{
  const proto=new ProtoCodec(schema),payload=proto.encode('ingame.RequestFire',{hordeId:998,amountHit:1,bulletId:71});
  const p=requestFrame(request(1050,new Writer().int(payload.length).bytes(payload).build()));
  assert.deepEqual(proto.decode('ingame.RequestFire',p.reader.proto()),{hordeId:998,amountHit:1,bulletId:71});
  assert.throws(()=>requestFrame(Buffer.from([0x90,0,3,1])));const bad=request(0);bad[0]|=0x40;assert.throws(()=>requestFrame(bad));
});

test('legacy players retain progress and get a persistent test-shell wallet; quick purchases are atomic',()=>{
  const dir=mkdtempSync(join(tmpdir(),'ica-qa-shop-')),file=join(dir,'qa.sqlite');
  const old=new DatabaseSync(file);
  old.exec("CREATE TABLE players(id INTEGER PRIMARY KEY AUTOINCREMENT,token_hash TEXT UNIQUE NOT NULL,name TEXT NOT NULL,gold INTEGER NOT NULL,ticket INTEGER NOT NULL DEFAULT 0,level INTEGER NOT NULL DEFAULT 40,inventory TEXT NOT NULL DEFAULT '{}',equips TEXT NOT NULL DEFAULT '[]',created_at INTEGER NOT NULL,updated_at INTEGER NOT NULL)");
  old.prepare('INSERT INTO players(token_hash,name,gold,inventory,equips,created_at,updated_at) VALUES(?,?,?,?,?,?,?)').run('old','Old guest',77777,'{"30050":1,"123456":2}','[30050]',1,1);old.close();
  let store=new Store(file);
  try{
    assert.equal(store.get(1).medal,1000);assert.equal(store.get(1).gold,77777);assert.equal(store.get(1).inventory[123456],2);assert.deepEqual(store.get(1).equips,[30050]);
    store.buyConsumable(1,10006,2);assert.equal(store.get(1).medal,960);assert.equal(store.get(1).inventory[10006],2);
    const before=store.get(1);for(const [id,amount]of [[10006,0],[10006,-1],[10006,201],[123456,1],[10006,1.5],[10007,200]])assert.throws(()=>store.buyConsumable(1,id,amount));
    assert.deepEqual(store.get(1),before);assert.throws(()=>store.equip(1,[10006]));store.consume(1,10006);store.consume(1,10006);assert.throws(()=>store.consume(1,10006));
    store.close();store=new Store(file);assert.equal(store.get(1).medal,960,'restart must not refill an existing wallet');assert.equal(store.get(1).inventory[10006],0);
    store.cheat(1,'kit');const kit=store.get(1);assert.equal(kit.gold,1077777);assert.equal(kit.medal,5960);assert.ok(PLAYTEST_ITEMS.every(item=>kit.inventory[item.id]===50));assert.ok(CATALOG.every(item=>kit.inventory[item.id]===1));
  }finally{store.close();rmSync(dir,{recursive:true,force:true});}
});

test('real quick-shop packets buy and consume items, block double activation and award a test boss only once',()=>{
  let clock=100000;const store=new Store(),game=new Game(store,schema,{now:()=>clock,random:()=>0}),guest=store.resolve().player;
  const ws=new EventEmitter();ws.readyState=1;ws.frames=[];ws.send=data=>ws.frames.push(unpack(data));ws.close=()=>assert.fail('valid playtest action disconnected');
  const c=game.attach(ws,guest),send=(id,body=Buffer.alloc(0))=>ws.emit('message',request(id,body),true),last=id=>ws.frames.filter(f=>f.id===id).at(-1).r;
  try{
    send(1165);const shop=last(1165);assert.equal(shop.short(),4);for(const item of PLAYTEST_ITEMS){assert.equal(shop.int(),item.id);assert.equal(shop.int(),item.id);assert.equal(shop.int(),item.price);assert.equal(shop.int(),-4);assert.equal(shop.int(),1);assert.equal(shop.int(),1);shop.int();shop.int();}assert.equal(shop.byte(),0);
    send(1122,new Writer().int(10006).int(2).build());assert.equal(last(1122).byte(),1);assert.equal(store.get(guest.id).inventory[10006],2);assert.equal(store.get(guest.id).medal,960);
    send(1122,new Writer().int(10006).int(0).build());assert.equal(last(1122).byte(),254);assert.equal(store.get(guest.id).medal,960);
    send(1001);send(1002);const use=id=>send(1008,new Writer().int(guest.id).int(id).byte(0).build());
    use(10006);assert.equal(last(1008).byte(),1);assert.equal(store.get(guest.id).inventory[10006],1);use(10006);assert.equal(last(1008).byte(),253);assert.equal(store.get(guest.id).inventory[10006],1);
    send(32700,new Writer().string('supplies').int(0).build());use(10007);assert.equal(last(1008).byte(),1);assert.equal(c.room.freezeUntil,clock+8000);use(10010);assert.equal(last(1008).byte(),1);assert.equal(c.room.freezeUntil,0);assert.equal(store.get(guest.id).inventory[10010],49);
    const before=store.get(guest.id);send(1008,new Writer().int(guest.id+1).int(10005).byte(0).build());assert.equal(last(1008).byte(),251);assert.deepEqual(store.get(guest.id),before);
    use(10005);const speedGold=store.get(guest.id).gold;send(1009,new Writer().int(10).int(123).double(.5).double(.5).double(-1).build());assert.equal(store.get(guest.id).gold,speedGold-20,'speed-up fire uses the same double shot budget as the client');
    clock+=18000;game.tick();assert.ok(ws.frames.some(f=>f.id===1012&&f.r.b[1]===0),'timed skills send a deactivation');
    for(const [id,fish]of c.room.fish)if(fish.type===20)c.room.fish.delete(id);
    send(32700,new Writer().string('boss').int(0).build());assert.equal([...c.room.fish.values()].filter(f=>f.type===20).length,1);
    const gold=store.get(guest.id).gold;send(32700,new Writer().string('defeat_boss').int(0).build());assert.equal(store.get(guest.id).gold,gold+500);const kill=new ProtoCodec(schema).decode('ingame.ResponseFire',last(1050).flat());assert.equal(kill.amountDead,1);assert.equal(kill.userId,guest.id);
    send(32700,new Writer().string('defeat_boss').int(0).build());assert.equal(store.get(guest.id).gold,gold+500,'missing boss never grants another reward');
    use(10007);assert.ok(c.room.freezeUntil>clock);const room=c.room;game.leave(c,false);assert.equal(room.freezeUntil,0,'leaving cannot strand the room in a frozen state');
  }finally{store.close();}
});
test('two guest clients see the same room, cannot impersonate ids, and repeated shots cannot award gold twice',async()=>{
  const app=createServer({store:new Store(),schema,random:()=>0});await new Promise(resolve=>app.server.listen(0,'127.0.0.1',resolve));const base='http://127.0.0.1:'+app.server.address().port;
  let a,b;try{
    const auth1=await fetch(base+'/api/qa/session'),g1=await auth1.json(),cookie1=auth1.headers.get('set-cookie').split(';')[0];
    const auth2=await fetch(base+'/api/qa/session'),g2=await auth2.json(),cookie2=auth2.headers.get('set-cookie').split(';')[0];assert.notEqual(g1.player.id,g2.player.id);
    a=await open(base,cookie1);b=await open(base,cookie2);await send(a,0);await send(b,0);
    await send(a,1,new Writer().string('').int(g2.player.id).build());await send(b,1);const own=await send(a,1106);assert.equal(own.int(),g1.player.id);
    await send(a,1001);await send(a,1002,new Writer().int(1).build(),1041);await send(b,1001);const zone=await send(b,1002,new Writer().int(1).build(),1041);
    zone.int();zone.int();const guns=zone.byte();for(let i=0;i<guns;i++){zone.int();zone.byte();zone.int();}assert.equal(zone.byte(),2);
    const room=app.game.rooms[0],fish=[...room.fish.values()].find(f=>f.type===1);assert.ok(fish);
    const before=app.store.get(g1.player.id).gold;const shot=new Writer().int(10).int(7).double(.5).double(.5).double(fish.id).build();await send(a,1009,shot);
    const peerReply=next(b,1050),proto=new ProtoCodec(schema),hit=proto.encode('ingame.RequestFire',{hordeId:fish.id,amountHit:1,bulletId:7});await send(a,1050,new Writer().int(hit.length).bytes(hit).build());
    const result=proto.decode('ingame.ResponseFire',(await peerReply).flat());assert.equal(result.amountDead,1);assert.equal(result.userId,g1.player.id);assert.equal(app.store.get(g1.player.id).gold,before+40);
    a.send(request(1009,shot));a.send(request(1050,new Writer().int(hit.length).bytes(hit).build()));await new Promise(resolve=>setTimeout(resolve,30));assert.equal(app.store.get(g1.player.id).gold,before+40);
    const response=await send(a,32700,new Writer().string('buy').int(CATALOG[0].id).build());assert.equal(JSON.parse(response.string()).ok,true);assert.equal(app.store.get(g1.player.id).inventory[CATALOG[0].id],1);
    await send(a,1023);
    const afterLeave=app.store.get(g1.player.id).gold;
    a.send(request(1009,shot));a.send(request(1050,new Writer().int(hit.length).bytes(hit).build()));
    await send(a,0);
    assert.equal(a.readyState,WebSocket.OPEN,'late shots after leaving preserve the connection');
    assert.equal(app.store.get(g1.player.id).gold,afterLeave,'late shots outside a room cannot spend or award gold');
    await send(a,1001);await send(a,1002,new Writer().int(1).build(),1041);
    const secondFish=[...room.fish.values()].find(f=>f.type===1);
    const beforeRejoin=app.store.get(g1.player.id).gold;
    await send(a,1009,new Writer().int(10).int(7).double(.5).double(.5).double(secondFish.id).build());
    assert.equal(app.store.get(g1.player.id).gold,beforeRejoin-10,'rejoining allows bullet ids to restart immediately');
  }finally{a?.terminate();b?.terminate();await app.close();}
});

test('simultaneous joins reserve at most four seats and leaving releases an unfinished reservation',()=>{
  const store=new Store(),game=new Game(store,schema),clients=[];
  try{
    for(let i=0;i<5;i++){
      const ws=new EventEmitter();ws.readyState=1;ws.frames=[];ws.send=data=>ws.frames.push(unpack(data));ws.close=()=>assert.fail('valid join disconnected');
      const c=game.attach(ws,store.resolve().player);clients.push(c);ws.emit('message',request(1001),true);
    }
    assert.deepEqual(clients.map(c=>c.room.id),[1,1,1,1,2]);
    for(const c of clients)c.ws.emit('message',request(1002),true);
    assert.equal(game.rooms[0].clients.size,4);assert.equal(game.rooms[1].clients.size,1);
    for(const c of clients)game.leave(c,false);
    assert.equal(game.rooms[0].reservations.size,0);
  }finally{store.close();}
});

test('rejected equipment preserves connection and hidden items remain in stored progress',()=>{
  const store=new Store(),game=new Game(store,schema),p=store.resolve().player;
  const ws=new EventEmitter();ws.readyState=1;ws.frames=[];ws.send=data=>ws.frames.push(unpack(data));ws.close=()=>assert.fail('rejected equipment disconnected the guest');
  const c=game.attach(ws,p);
  try{
    store.mutate(p.id,p=>{p.inventory[123456]=1;p.inventory[30081]=1;});
    const before=store.get(p.id).gold;store.buy(p.id,31017);assert.equal(store.get(p.id).gold,before,'compatible base alias is already owned');
    ws.emit('message',request(1123,new Writer().byte(1).int(123456).build()),true);
    assert.equal(ws.frames.find(f=>f.id===1123).r.byte(),0);
    assert.equal(store.get(p.id).inventory[123456],1,'hidden owned items are preserved');
    const inv=new ProtoCodec(schema).decode('inventory.ResponseInventoryList',ws.frames.find(f=>f.id===5022).r.flat());
    assert.ok(inv.simpleItems.every(item=>item.itemId!==123456));
    ws.emit('message',request(0),true);assert.equal(ws.frames.at(-1).id,0);
    store.equip(p.id,[30081]);assert.deepEqual(store.get(p.id).equips,[30081]);
  }finally{store.close();}
});
test('a new guest wears the starter gun, an existing one keeps its own choice',()=>{
  const store=new Store(':memory:');
  try{
    const first=store.resolve(null);store.grantBases(first.player.id);
    assert.deepEqual(store.equipStarter(first.player.id).equips,[31017],'new guest starts with Ca Si Nhi on');
    store.equip(first.player.id,[30050]);
    assert.deepEqual(store.equipStarter(first.player.id).equips,[30050],'a chosen gun is never replaced');
    const second=store.resolve(null);
    assert.deepEqual(store.equipStarter(second.player.id).equips,[],'nothing is worn when the gun is not owned');
  }finally{store.close();}
});
test('byte ranges bypass gzip and health does not require a game account',async()=>{
  const dir=mkdtempSync(join(tmpdir(),'ica-qa-static-'));writeFileSync(join(dir,'index.js'),'0123456789');writeFileSync(join(dir,'index.js.gz'),'compressed');
  const app=createServer({store:new Store(),schema,root:dir});await new Promise(resolve=>app.server.listen(0,'127.0.0.1',resolve));const base='http://127.0.0.1:'+app.server.address().port;
  try{assert.equal((await fetch(base+'/healthz')).status,200);const r=await fetch(base+'/index.js',{headers:{Range:'bytes=2-4','Accept-Encoding':'gzip'}});assert.equal(r.status,206);assert.equal(await r.text(),'234');assert.equal(r.headers.get('content-encoding'),null);
    const versioned=await fetch(base+'/releases/qa-v2-abc/index.js',{headers:{Range:'bytes=2-4','Accept-Encoding':'gzip'}});assert.equal(await versioned.text(),'234');assert.match(versioned.headers.get('cache-control'),/immutable/);
  }finally{await app.close();rmSync(dir,{recursive:true,force:true});}
});
