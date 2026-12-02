import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {WebSocketServer} from 'ws';
import {Store,CATALOG} from './store.js';
import {Game} from './game.js';
import {PLAYTEST_ITEMS} from './playtest_items.js';
import {TRAFFIC_REVISION} from './fish_traffic.js';

const here=path.dirname(fileURLToPath(import.meta.url));
const COOKIE='ica_qa_guest';
function cookie(req){return (req.headers.cookie??'').split(';').map(x=>x.trim()).find(x=>x.startsWith(COOKIE+'='))?.slice(COOKIE.length+1);}
function json(res,status,data,extra={}){res.writeHead(status,{'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store',...extra});res.end(JSON.stringify(data));}
export function createServer({store,root=path.resolve(here,'../public'),schema,now=Date.now,random=Math.random,autoBases=false}={}) {
  store??=new Store(path.join(process.env.DATA_DIR||path.resolve(here,'../data'),'qa.sqlite'));
  schema??=JSON.parse(fs.readFileSync(path.resolve(here,'../protocol/proto_schema.json'),'utf8'));
  const game=new Game(store,schema,{now,random});
  const server=http.createServer((req,res)=>{
    try {
      const url=new URL(req.url,'http://localhost');
      if(url.pathname==='/healthz'){json(res,200,{ok:true,mode:'independent-qa',gameBackend:'private-prototype',uiVersion:1,uiRevision:'classic-restored',collections:CATALOG.length,playtestItems:PLAYTEST_ITEMS.length,fishTraffic:TRAFFIC_REVISION,roomTransition:'late-shots-safe',sessions:game.clients.size});return;}
      if(url.pathname==='/version.txt'){res.writeHead(200,{'Content-Type':'text/plain','Cache-Control':'no-store'});res.end('ICA Skin QA independent 1.1.1 · original wardrobe restored\n');return;}
      if(url.pathname==='/api/qa/session'){
        if(req.method!=='GET'){json(res,405,{error:'Method not allowed'});return;}
        const s=store.resolve(cookie(req));if(autoBases)s.player=store.grantBases(s.player.id);if(autoBases&&s.isNew)s.player=store.equipStarter(s.player.id);const secure=req.headers['x-forwarded-proto']==='https'||process.env.NODE_ENV==='production';
        json(res,200,{player:s.player,catalog:CATALOG,mode:'independent-qa'},s.isNew?{'Set-Cookie':`${COOKIE}=${s.token}; Max-Age=2592000; Path=/; HttpOnly; SameSite=Lax${secure?'; Secure':''}`} : {});return;
      }
      if(url.pathname.startsWith('/api/')){json(res,404,{error:'Unknown prototype API'});return;}
      if(!['GET','HEAD'].includes(req.method)){json(res,405,{error:'Method not allowed'});return;}
      const releasePath=/^\/releases\/[a-z0-9-]+\//.test(url.pathname);
      const relative=decodeURIComponent(url.pathname.replace(/^\/releases\/[a-z0-9-]+\//,'/'));
      let filename=path.resolve(root,'.'+(relative==='/'?'/index.html':relative));
      if(!filename.startsWith(path.resolve(root)+path.sep)){json(res,403,{error:'Forbidden'});return;}
      if(!fs.existsSync(filename)||!fs.statSync(filename).isFile()){
        if(url.pathname==='/'){res.writeHead(200,{'Content-Type':'text/html; charset=utf-8'});res.end('<h1>ICA QA server đang chạy</h1><p>Đang chuẩn bị bản web.</p>');return;}
        json(res,404,{error:'Not found'});return;
      }
      const mime={'.html':'text/html; charset=utf-8','.js':'application/javascript','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png','.svg':'image/svg+xml','.json':'application/json'};
      const headers={'Content-Type':mime[path.extname(filename)]||'application/octet-stream','Cache-Control':releasePath?'public, max-age=31536000, immutable':'no-store','Accept-Ranges':'bytes','X-Content-Type-Options':'nosniff','Vary':'Accept-Encoding'};
      const size=fs.statSync(filename).size;let start=0,end=size-1,status=200;
      if(req.headers.range){const m=/^bytes=(\d*)-(\d*)$/.exec(req.headers.range);if(!m||(!m[1]&&!m[2])){res.writeHead(416,{'Content-Range':`bytes */${size}`});res.end();return;}if(m[1]){start=Number(m[1]);if(m[2])end=Math.min(end,Number(m[2]));}else start=Math.max(0,size-Number(m[2]));if(start>end||start>=size){res.writeHead(416,{'Content-Range':`bytes */${size}`});res.end();return;}status=206;headers['Content-Range']=`bytes ${start}-${end}/${size}`;}
      else if(/\bgzip\b/.test(req.headers['accept-encoding']||'')&&fs.existsSync(filename+'.gz')){filename+='.gz';headers['Content-Encoding']='gzip';end=fs.statSync(filename).size-1;}
      headers['Content-Length']=end-start+1;res.writeHead(status,headers);
      if(req.method==='HEAD'){res.end();return;}
      fs.createReadStream(filename,{start,end}).on('error',()=>res.destroy()).pipe(res);
    }catch{if(!res.headersSent)json(res,400,{error:'Invalid request'});else res.destroy();}
  });
  const wss=new WebSocketServer({noServer:true,maxPayload:4*1024*1024,perMessageDeflate:false});
  server.on('upgrade',(req,socket,head)=>{
    try{
      const url=new URL(req.url,'http://localhost');
      const origin=new URL(req.headers.origin||'http://invalid');
      const allowed=origin.host===req.headers.host;
      const p=store.lookup(cookie(req));
      if(url.pathname!=='/prototype-socket'||!allowed||!p){socket.end('HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n');return;}
      wss.handleUpgrade(req,socket,head,ws=>{ws.alive=true;ws.on('pong',()=>ws.alive=true);game.attach(ws,p);});
    }catch{socket.end('HTTP/1.1 400 Bad Request\r\n\r\n');}
  });
  const tick=setInterval(()=>game.tick(),100),heartbeat=setInterval(()=>{for(const ws of wss.clients){if(!ws.alive){ws.terminate();continue;}ws.alive=false;ws.ping();}},30000);
  tick.unref();heartbeat.unref();
  return {server,game,store,close:async()=>{clearInterval(tick);clearInterval(heartbeat);for(const ws of wss.clients)ws.terminate();await new Promise(resolve=>wss.close(resolve));await new Promise(resolve=>server.close(resolve));store.close();}};
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  // every guest owns all the base guns, to test the skin ownership flow from them (QA_AUTO_BASES=0 turns it off)
  const app=createServer({autoBases:process.env.QA_AUTO_BASES!=='0'});app.server.listen(Number(process.env.PORT||8789),process.env.HOST||'0.0.0.0',()=>process.stdout.write(JSON.stringify({event:'qa_ready',port:app.server.address().port,backend:'independent'})+'\n'));
  for(const signal of ['SIGTERM','SIGINT'])process.once(signal,()=>app.close().then(()=>process.exit(0)));
}
