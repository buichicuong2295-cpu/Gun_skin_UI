import { DatabaseSync } from 'node:sqlite';
import { mkdirSync, existsSync, readFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { randomBytes, createHash } from 'node:crypto';

const sourceCatalog=new URL('../../../protocol/skin_test_catalog.json',import.meta.url);
const packagedCatalog=new URL('../protocol/skin_test_catalog.json',import.meta.url);
const collections=JSON.parse(readFileSync(existsSync(sourceCatalog)?sourceCatalog:packagedCatalog,'utf8')).collections;
export const CATALOG=collections.map(entry=>({id:entry.base_id,name:entry.name,aliases:entry.aliases,price:10000}));
export const itemAllowed=id=>CATALOG.some(item=>item.id===id||item.aliases.includes(id));
export class Store {
  constructor(file=':memory:',now=Date.now) {
    if(file!==':memory:')mkdirSync(dirname(file),{recursive:true});
    this.now=now;this.db=new DatabaseSync(file);
    this.db.exec('PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000;');
    this.db.exec(`CREATE TABLE IF NOT EXISTS players(id INTEGER PRIMARY KEY AUTOINCREMENT,token_hash TEXT UNIQUE NOT NULL,name TEXT NOT NULL,gold INTEGER NOT NULL,ticket INTEGER NOT NULL DEFAULT 0,level INTEGER NOT NULL DEFAULT 40,inventory TEXT NOT NULL DEFAULT '{}',equips TEXT NOT NULL DEFAULT '[]',created_at INTEGER NOT NULL,updated_at INTEGER NOT NULL);`);
  }
  hash(token){return createHash('sha256').update(token).digest('hex');}
  resolve(token) {
    if(typeof token==='string'&&/^[a-f0-9]{64}$/.test(token)) {const p=this.db.prepare('SELECT * FROM players WHERE token_hash=?').get(this.hash(token));if(p)return {player:this.unpack(p),token,isNew:false};}
    const fresh=randomBytes(32).toString('hex'),t=this.now();
    const r=this.db.prepare('INSERT INTO players(token_hash,name,gold,created_at,updated_at) VALUES (?,?,?,?,?)').run(this.hash(fresh),'Khách QA',100000,t,t);
    const id=Number(r.lastInsertRowid);this.db.prepare('UPDATE players SET name=? WHERE id=?').run('Khách '+id,id);
    return {player:this.get(id),token:fresh,isNew:true};
  }
  lookup(token){if(typeof token!=='string'||!/^[a-f0-9]{64}$/.test(token))return null;const row=this.db.prepare('SELECT * FROM players WHERE token_hash=?').get(this.hash(token));return row?this.unpack(row):null;}
  unpack(row){return {id:row.id,name:row.name,gold:row.gold,ticket:row.ticket,level:row.level,inventory:JSON.parse(row.inventory),equips:JSON.parse(row.equips)};}
  get(id){const row=this.db.prepare('SELECT * FROM players WHERE id=?').get(id);if(!row)throw Error('Unknown player');return this.unpack(row);}
  mutate(id,fn){this.db.exec('BEGIN IMMEDIATE');try{const p=this.get(id);fn(p);if(!Number.isSafeInteger(p.gold)||p.gold<0||p.gold>1e12||!Number.isSafeInteger(p.ticket)||p.ticket<0||p.ticket>1e9)throw Error('Invalid balance');this.db.prepare('UPDATE players SET gold=?,ticket=?,level=?,inventory=?,equips=?,updated_at=? WHERE id=?').run(p.gold,p.ticket,p.level,JSON.stringify(p.inventory),JSON.stringify(p.equips),this.now(),id);this.db.exec('COMMIT');return p;}catch(e){this.db.exec('ROLLBACK');throw e;}}
  cheat(id,action){return this.mutate(id,p=>{if(action==='gold')p.gold+=1000000;else if(action==='ticket')p.ticket+=10000;else if(action==='bases'){for(const item of CATALOG)p.inventory[item.id]=1;}else if(action==='pearls'||action==='boss'){}else throw Error('Unknown cheat');});}
  buy(id,itemId){const item=CATALOG.find(x=>x.id===itemId);if(!item)throw Error('Unknown item');return this.mutate(id,p=>{if(p.inventory[itemId]||item.aliases.some(alias=>p.inventory[alias]))return;if(p.gold<item.price)throw Error('Not enough gold');p.gold-=item.price;p.inventory[itemId]=1;});}
  equip(id,ids){if(!Array.isArray(ids)||ids.length>16||ids.some(x=>!Number.isSafeInteger(x)))throw Error('Invalid equipment');return this.mutate(id,p=>{if(ids.some(x=>x!==0&&(!p.inventory[x]||!itemAllowed(x))))throw Error('Item not owned or outside test scope');p.equips=[...new Set(ids.filter(x=>x>0))];});}
  close(){this.db.close();}
}
