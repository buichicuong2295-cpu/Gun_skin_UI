import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {EventEmitter} from 'node:events';
import {Store} from '../src/store.js';
import {Game} from '../src/game.js';
import {Reader,Writer} from '../src/codec.js';
import {PATHS,fishPosition,waveSeconds,MAX_REGULAR_FISH} from '../src/fish_traffic.js';

const schema=JSON.parse(fs.readFileSync(new URL('../protocol/proto_schema.json',import.meta.url)));
function setup(random=()=>.4){
  let now=100000;
  const store=new Store(),game=new Game(store,schema,{now:()=>now,random});
  const ws=new EventEmitter();ws.readyState=1;ws.frames=[];ws.send=data=>ws.frames.push(Buffer.from(data));ws.close=()=>assert.fail('traffic disconnected client');
  const c=game.attach(ws,store.resolve().player);
  game.command(c,{id:1001,reader:new Reader(Buffer.alloc(0))});game.command(c,{id:1002,reader:new Reader(Buffer.alloc(0))});
  return {game,store,c,advance:ms=>{now+=ms;game.tick();},now:()=>now};
}
const onTable=p=>p&&p[0]>0&&p[0]<640&&p[1]>100&&p[1]<1060;

test('traffic data comes from native paths and the old identical path/phase reproduces the reported pile',()=>{
  const bytes=fs.readFileSync(new URL('../../../assets/common/config/common/orbit_new.bin',import.meta.url));
  assert.equal(createHash('sha256').update(bytes).digest('hex'),PATHS.sha256);
  const orbit=new Map();for(let i=0;i<bytes.length;){const id=bytes[i],size=bytes.readUInt16LE(i+1);orbit.set(id,bytes.subarray(i+3,i+3+size));i+=3+size;}
  for(const route of PATHS.routes){const data=orbit.get(route.id);assert.ok(data);for(let frame=0;frame<data.length/8-1;frame+=6){const actual=fishPosition({orbit:route.id,appear:0},frame/30);assert.ok(Math.abs(actual[0]-(data.readFloatLE(frame*8)+768)*640/1536)<.001);assert.ok(Math.abs(actual[1]-(data.readFloatLE(frame*8+4)+1024)*1136/2048)<.001);}}
  const old=orbit.get(107);assert.ok(old);const oldPositions=Array.from({length:10},()=>[old.readFloatLE(60*8),old.readFloatLE(60*8+4)]);
  assert.equal(new Set(oldPositions.map(JSON.stringify)).size,1,'all ten old spawns occupy one point at two seconds');
});

test('initial tank is spread out; continuous spawning has no persistent piles, duplicate bosses or expired targets',()=>{
  let maximumNear=0,minimumVisible=99,totalSpawns=0;
  for(let seed=1;seed<=6;seed++){
    let state=seed;const run=setup(()=>{state=(Math.imul(state,1664525)+1013904223)>>>0;return state/2**32;});
    try{
      assert.ok(run.c.room.fish.size>=7,'seeded tank is populated');assert.ok(new Set([...run.c.room.fish.values()].map(f=>f.orbit)).size>=6,'native routes are visibly varied');
      const boss=run.game.spawn(run.c.room,true);for(let tap=0;tap<10;tap++)assert.equal(run.game.spawn(run.c.room,true).id,boss.id,'repeated boss taps reuse the live boss');
      const closeFor=new Map();
      for(let tick=0;tick<600;tick++){
        run.advance(200);const time=waveSeconds(run.c.room,run.now()),fish=[...run.c.room.fish.values()];
        assert.ok(fish.filter(f=>f.type!==20).length<=MAX_REGULAR_FISH);assert.ok(fish.filter(f=>f.type===20).length<=1);
        const visible=fish.map(f=>[f,fishPosition(f,time)]).filter(([,p])=>onTable(p));minimumVisible=Math.min(minimumVisible,visible.length);
        assert.ok(fish.every(f=>time<f.appear+f.duration),'finished orbits cannot remain targetable');
        const activePairs=new Set();
        for(let a=0;a<visible.length;a++)for(let b=a+1;b<visible.length;b++){
          const [fa,pa]=visible[a],[fb,pb]=visible[b],key=[fa.id,fb.id].sort((a,b)=>a-b).join(':');
          if(Math.hypot(pa[0]-pb[0],pa[1]-pb[1])<35){activePairs.add(key);const duration=(closeFor.get(key)||0)+.2;closeFor.set(key,duration);maximumNear=Math.max(maximumNear,duration);assert.ok(duration<1.5,'fish may cross but must not travel stuck together');}
        }
        for(const key of closeFor.keys())if(!activePairs.has(key))closeFor.delete(key);
      }
      totalSpawns+=run.game.nextFish-1;
    }finally{run.store.close();}
  }
  console.log(JSON.stringify({maximumNearSeconds:maximumNear,minimumVisible,totalSpawns,simulatedSeconds:720,screen_capture:false}));
});

test('freeze, early defrost, mid-freeze join and an empty room preserve a coherent fish clock',()=>{
  const run=setup();try{
    run.advance(3000);run.store.cheat(run.c.id,'supplies');
    const fish=[...run.c.room.fish.values()][0],before=fishPosition(fish,waveSeconds(run.c.room,run.now()));
    run.game.useItem(run.c,run.c.id,10007);run.advance(2000);
    assert.deepEqual(fishPosition(fish,waveSeconds(run.c.room,run.now())),before,'frozen fish do not move or jump');
    const ws=new EventEmitter();ws.readyState=1;ws.frames=[];ws.send=data=>ws.frames.push(Buffer.from(data));
    const peer=run.game.attach(ws,run.store.resolve().player);run.game.command(peer,{id:1001,reader:new Reader(Buffer.alloc(0))});run.game.command(peer,{id:1002,reader:new Reader(Buffer.alloc(0))});
    const frame=ws.frames.filter(b=>b.readUInt16BE(4)===1007).at(-1),r=new Reader(frame.subarray(7));assert.equal(r.byte(),1);r.int();const sentTime=r.double()/1000,count=r.short();
    for(let i=0;i<count;i++){r.double();r.int();r.int();r.int();r.int();r.int();r.int();r.byte();assert.equal(r.byte(),255);}
    assert.equal(r.byte(),0);assert.equal(r.int(),8);const began=r.double()/1000,remaining=began+8-sentTime;assert.ok(Math.abs(remaining-6)<.001);
    assert.ok(Math.abs(sentTime-(8-remaining)-waveSeconds(run.c.room,run.now()))<.011,'a new player resumes the same frozen pose');
    run.game.useItem(run.c,run.c.id,10010);assert.deepEqual(fishPosition(fish,waveSeconds(run.c.room,run.now())),before);
    run.advance(200);assert.ok(Math.abs(waveSeconds(run.c.room,run.now())-3.2)<.001,'defrost resumes from the paused time');
    const room=run.c.room;run.game.leave(peer,false);run.game.leave(run.c,false);run.advance(60000);const reset=run.game.roomFor(run.c);assert.equal(reset,room);assert.equal(reset.fish.size,0);assert.equal(waveSeconds(reset,run.now()),0,'returning to an empty tank starts fresh instead of replaying stale fish');
  }finally{run.store.close();}
});

test('refilling an empty shared tank informs existing players but sends only one initial snapshot to a newcomer',()=>{
  const run=setup();try{
    run.c.room.fish.clear();const oldFrames=run.c.ws.frames.length;
    const ws=new EventEmitter();ws.readyState=1;ws.frames=[];ws.send=data=>ws.frames.push(Buffer.from(data));
    const peer=run.game.attach(ws,run.store.resolve().player);run.game.command(peer,{id:1001,reader:new Reader(Buffer.alloc(0))});run.game.command(peer,{id:1002,reader:new Reader(Buffer.alloc(0))});
    const snapshots=ws.frames.filter(b=>b.readUInt16BE(4)===1007),updates=run.c.ws.frames.slice(oldFrames).filter(b=>b.readUInt16BE(4)===1007);
    assert.equal(snapshots.length,1,'new player does not instantiate delta fish and then duplicate them with a full snapshot');
    assert.equal(snapshots[0][7],1);assert.equal(updates.length,run.c.room.fish.size);assert.ok(updates.every(b=>b[7]===0),'existing players see each replenished fish without resetting their wave');
  }finally{run.store.close();}
});
