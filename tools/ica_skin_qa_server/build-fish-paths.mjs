import fs from 'node:fs';
import {createHash} from 'node:crypto';

const source=new URL('../../assets/common/config/common/orbit_new.bin',import.meta.url);
const bytes=fs.readFileSync(source),meta=JSON.parse(fs.readFileSync(new URL('../../assets/common/config/fish_meta.json',import.meta.url)));
const selected=new Set([1,2,3,4,7,8,11,14,16,19,21,23,26,28,31,34,36,39,48,49,63,64,69,70]);
const routes=[];
for(let offset=0;offset<bytes.length;){
  const id=bytes[offset],length=bytes.readUInt16LE(offset+1);offset+=3;
  if(length%8||offset+length>bytes.length)throw Error('Invalid orbit binary');
  if(selected.has(id)){
    const points=[];
    for(let i=0;i<length/8;i+=6)points.push([Number(((bytes.readFloatLE(offset+i*8)+768)*640/1536).toFixed(3)),Number(((bytes.readFloatLE(offset+i*8+4)+1024)*1136/2048).toFixed(3))]);
    const last=length/8-1;
    points.push([Number(((bytes.readFloatLE(offset+last*8)+768)*640/1536).toFixed(3)),Number(((bytes.readFloatLE(offset+last*8+4)+1024)*1136/2048).toFixed(3))]);
    routes.push({id,frames:length/8,duration:(length/8-1)/30,step:6,points});
  }
  offset+=length;
}
if(routes.length!==selected.size)throw Error('Missing selected native orbit');
const radii=Object.fromEntries([1,2,3,4,5,6,7,8,9,10,20].map(id=>{const f=meta.fish[id];return [id,Math.round(Math.max(f.w,f.h)*f.spriteScale*f.minScale/2)];}));
const out={source:'orbit_new.bin',sha256:createHash('sha256').update(bytes).digest('hex'),fps:30,width:640,height:1136,radii,routes};
fs.writeFileSync(new URL('protocol/fish_paths.json',import.meta.url),JSON.stringify(out)+'\n');
console.log(JSON.stringify({routes:routes.length,bytes:Buffer.byteLength(JSON.stringify(out))}));
