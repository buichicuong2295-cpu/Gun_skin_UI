import { DatabaseSync } from 'node:sqlite';
import { mkdirSync, existsSync, readFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { randomBytes, createHash } from 'node:crypto';
import {PLAYTEST_ITEMS,playtestItem} from './playtest_items.js';

const sourceCatalog=new URL('../../../protocol/skin_test_catalog.json',import.meta.url);
const packagedCatalog=new URL('../protocol/skin_test_catalog.json',import.meta.url);
const collections=JSON.parse(readFileSync(existsSync(sourceCatalog)?sourceCatalog:packagedCatalog,'utf8')).collections;
export const CATALOG=collections.map(entry=>({id:entry.base_id,name:entry.name,aliases:entry.aliases,price:10000}));
const sourceAccessories=new URL('../../../protocol/skin_test_accessories.json',import.meta.url);
const packagedAccessories=new URL('../protocol/skin_test_accessories.json',import.meta.url);
const accessoryFile=existsSync(sourceAccessories)?sourceAccessories:packagedAccessories;
// every wing and bullet trail of the game: owned and equippable by any guest, to try them for real
const accessories=existsSync(accessoryFile)?JSON.parse(readFileSync(accessoryFile,'utf8')):{wings:[],trails:[]};
export const ACCESSORY_IDS=[...new Set([...accessories.wings,...accessories.trails])];
const accessorySet=new Set(ACCESSORY_IDS);
// the base guns every new playtester owns; the other catalog guns stay in the inventory, not owned
export const STARTER_BASE_IDS=[20997,31017,30050];
export const STARTER_EQUIP_ID=31017;  // Ca Sĩ Nhí: worn by every new guest
export const equipmentAllowed=id=>CATALOG.some(item=>item.id===id||item.aliases.includes(id))||accessorySet.has(id);
export const itemAllowed=id=>equipmentAllowed(id)||Boolean(playtestItem(id));
export class Store {
  constructor(file=':memory:',now=Date.now) {
    if(file!==':memory:')mkdirSync(dirname(file),{recursive:true});
    this.now=now;this.db=new DatabaseSync(file);
    this.db.exec('PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000;');
    this.db.exec(`CREATE TABLE IF NOT EXISTS players(id INTEGER PRIMARY KEY AUTOINCREMENT,token_hash TEXT UNIQUE NOT NULL,name TEXT NOT NULL,gold INTEGER NOT NULL,ticket INTEGER NOT NULL DEFAULT 0,level INTEGER NOT NULL DEFAULT 40,inventory TEXT NOT NULL DEFAULT '{}',equips TEXT NOT NULL DEFAULT '[]',created_at INTEGER NOT NULL,updated_at INTEGER NOT NULL);`);
    if(!this.db.prepare('PRAGMA table_info(players)').all().some(column=>column.name==='medal'))this.db.exec('ALTER TABLE players ADD COLUMN medal INTEGER NOT NULL DEFAULT 1000');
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
  unpack(row){return {id:row.id,name:row.name,gold:row.gold,ticket:row.ticket,medal:row.medal,level:row.level,inventory:JSON.parse(row.inventory),equips:JSON.parse(row.equips)};}
  get(id){const row=this.db.prepare('SELECT * FROM players WHERE id=?').get(id);if(!row)throw Error('Unknown player');return this.unpack(row);}
  mutate(id,fn){this.db.exec('BEGIN IMMEDIATE');try{const p=this.get(id);fn(p);if(!Number.isSafeInteger(p.gold)||p.gold<0||p.gold>1e12||!Number.isSafeInteger(p.ticket)||p.ticket<0||p.ticket>1e9||!Number.isSafeInteger(p.medal)||p.medal<0||p.medal>1e9)throw Error('Invalid balance');this.db.prepare('UPDATE players SET gold=?,ticket=?,medal=?,level=?,inventory=?,equips=?,updated_at=? WHERE id=?').run(p.gold,p.ticket,p.medal,p.level,JSON.stringify(p.inventory),JSON.stringify(p.equips),this.now(),id);this.db.exec('COMMIT');return p;}catch(e){this.db.exec('ROLLBACK');throw e;}}
  cheat(id,action){return this.mutate(id,p=>{if(action==='gold')p.gold+=1000000;else if(action==='ticket')p.ticket+=10000;else if(action==='bases'){for(const item of CATALOG)p.inventory[item.id]=1;}else if(action==='kit'||action==='supplies'){p.medal+=5000;for(const item of PLAYTEST_ITEMS)p.inventory[item.id]=(p.inventory[item.id]||0)+50;if(action==='kit'){p.gold+=1000000;for(const item of CATALOG)p.inventory[item.id]=1;}}else if(action==='pearls'||action==='boss'){}else throw Error('Unknown cheat');});}
  /** Gives the player every base gun of the test catalog and every wing / bullet trail (those they do not have yet); returns the player. */
  grantBases(id){return this.mutate(id,p=>{for(const item of CATALOG){const ids=[item.id,...item.aliases];if(STARTER_BASE_IDS.includes(item.id)){if(!ids.some(x=>p.inventory[x]))p.inventory[item.id]=1;}else{for(const x of ids)delete p.inventory[x];p.equips=p.equips.filter(e=>!ids.includes(e));}}for(const accessory of ACCESSORY_IDS){if(!p.inventory[accessory])p.inventory[accessory]=1;}});}
  /** A brand new guest starts with the starter gun already on (so testers need not open the inventory first): only when
   *  nothing is equipped yet and the gun is owned. Returns the player. */
  equipStarter(id){return this.mutate(id,p=>{if(p.equips.length===0&&p.inventory[STARTER_EQUIP_ID])p.equips=[STARTER_EQUIP_ID];});}
  buy(id,itemId){const item=CATALOG.find(x=>x.id===itemId);if(!item)throw Error('Unknown item');return this.mutate(id,p=>{if(p.inventory[itemId]||item.aliases.some(alias=>p.inventory[alias]))return;if(p.gold<item.price)throw Error('Not enough gold');p.gold-=item.price;p.inventory[itemId]=1;});}
  buyConsumable(id,itemId,amount){const item=playtestItem(itemId);if(!item||!Number.isInteger(amount)||amount<1||amount>200)throw Error('Invalid shop purchase');return this.mutate(id,p=>{if(p.medal<item.price*amount)throw Error('Not enough medal');const quantity=(p.inventory[itemId]||0)+amount;if(quantity>1000000)throw Error('Inventory full');p.medal-=item.price*amount;p.inventory[itemId]=quantity;});}
  consume(id,itemId){if(!playtestItem(itemId))throw Error('Unknown consumable');return this.mutate(id,p=>{if(!(p.inventory[itemId]>0))throw Error('No item');p.inventory[itemId]-=1;});}
  equip(id,ids){if(!Array.isArray(ids)||ids.length>16||ids.some(x=>!Number.isSafeInteger(x)))throw Error('Invalid equipment');return this.mutate(id,p=>{if(ids.some(x=>x!==0&&(!p.inventory[x]||!equipmentAllowed(x))))throw Error('Item not owned or outside test scope');p.equips=[...new Set(ids.filter(x=>x>0))];});}
  close(){this.db.close();}
}
