import { inflateSync } from 'node:zlib';

const MAX = 4 * 1024 * 1024;
export class Writer {
  parts = [];
  byte(v) { const b=Buffer.alloc(1);b.writeUInt8(v&255);this.parts.push(b);return this; }
  short(v) { const b=Buffer.alloc(2);b.writeUInt16BE(v&65535);this.parts.push(b);return this; }
  int(v) { const b=Buffer.alloc(4);b.writeInt32BE(v|0);this.parts.push(b);return this; }
  double(v) { if(!Number.isFinite(v))throw Error('Invalid number');const b=Buffer.alloc(8);b.writeDoubleBE(v);this.parts.push(b);return this; }
  string(v) { const b=Buffer.from(String(v),'utf8');if(b.length>65535)throw Error('String too large');return this.short(b.length).bytes(b); }
  bytes(b) { this.parts.push(Buffer.from(b));return this; }
  flat(b) { const n=Buffer.alloc(4);n.writeUInt32LE(b.length);return this.bytes(n).bytes(b); }
  build() { return Buffer.concat(this.parts); }
}
export class Reader {
  constructor(b) { this.b=Buffer.from(b);this.p=0; }
  need(n) { if(n<0||this.p+n>this.b.length)throw Error('Truncated packet'); }
  byte() { this.need(1);return this.b[this.p++]; }
  short() { this.need(2);const v=this.b.readUInt16BE(this.p);this.p+=2;return v; }
  int() { this.need(4);const v=this.b.readInt32BE(this.p);this.p+=4;return v; }
  double() { this.need(8);const v=this.b.readDoubleBE(this.p);this.p+=8;if(!Number.isFinite(v))throw Error('Invalid number');return v; }
  string() { const n=this.short();this.need(n);const s=this.b.toString('utf8',this.p,this.p+n);this.p+=n;return s; }
  flat() { this.need(4);const n=this.b.readUInt32LE(this.p);this.p+=4;this.need(n);const b=this.b.subarray(this.p,this.p+n);this.p+=n;return b; }
  proto() { this.need(4);const n=this.b.readUInt32BE(this.p);this.p+=4;this.need(n);const b=this.b.subarray(this.p,this.p+n);this.p+=n;return b; }
}
export function response(id,payload=Buffer.alloc(0),error=0) {
  const body=new Writer().byte(id===0?0:1).short(id).byte(error).bytes(payload).build();
  const big=body.length>65535;
  const header=Buffer.alloc(big?5:3);header[0]=big?0x98:0x90;
  if(big)header.writeUInt32BE(body.length,1);else header.writeUInt16BE(body.length,1);
  return Buffer.concat([header,body]);
}
export function requestFrame(data) {
  const b=Buffer.from(data);if(b.length<6||b.length>MAX)throw Error('Invalid frame size');
  const big=!!(b[0]&8), offset=big?5:3;
  if(b.length<offset)throw Error('Truncated frame');
  const size=big?b.readUInt32BE(1):b.readUInt16BE(1);
  if(size!==b.length-offset||(b[0]&0x40))throw Error('Invalid frame header');
  const body=(b[0]&32)?inflateSync(b.subarray(offset),{maxOutputLength:MAX}):b.subarray(offset);
  if(body.length<3)throw Error('Missing command');
  return {id:body.readUInt16BE(1),reader:new Reader(body.subarray(3))};
}

function vint(v) { let n=BigInt(v);if(n<0)n=BigInt.asUintN(64,n);const a=[];do{let x=Number(n&127n);n>>=7n;if(n)x|=128;a.push(x);}while(n);return Buffer.from(a); }
function readV(b,state) { let n=0n;for(let i=0;i<10;i++){if(state.p>=b.length)throw Error('Truncated varint');const x=b[state.p++];n|=BigInt(x&127)<<BigInt(7*i);if(!(x&128))return n;}throw Error('Oversized varint'); }
const full=t=>t.startsWith('ica.proto.')?t:'ica.proto.'+t;
export class ProtoCodec {
  constructor(schema) { this.schema=schema; }
  encode(type,obj,depth=0) {
    if(depth>24||!obj||typeof obj!=='object')throw Error('Invalid message');
    const fields=this.schema[full(type)];if(!fields)throw Error('Unknown message '+type);
    const out=[];
    for(const [no,[name,t,label,mapKey]] of Object.entries(fields)) {
      const value=obj[name];if(value===undefined||value===null)continue;
      if(label==='map') { for(const [k,v] of Object.entries(value)){const item=Buffer.concat([this.field(1,mapKey,k,depth),this.field(2,t,v,depth)]);out.push(vint((Number(no)<<3)|2),vint(item.length),item);} }
      else for(const v of label==='repeated'?value:[value])out.push(this.field(Number(no),t,v,depth));
    }
    return Buffer.concat(out);
  }
  field(no,t,v,depth) {
    let wire=0,body;
    if(this.schema[t]){wire=2;body=this.encode(t,v,depth+1);body=Buffer.concat([vint(body.length),body]);}
    else if(t==='string'||t==='bytes'){wire=2;body=t==='bytes'?Buffer.from(v):Buffer.from(String(v));body=Buffer.concat([vint(body.length),body]);}
    else if(t==='double'||t==='fixed64'||t==='sfixed64'){wire=1;body=Buffer.alloc(8);if(t==='double')body.writeDoubleLE(Number(v));else body.writeBigUInt64LE(BigInt.asUintN(64,BigInt(v)));}
    else if(t==='float'||t==='fixed32'||t==='sfixed32'){wire=5;body=Buffer.alloc(4);if(t==='float')body.writeFloatLE(Number(v));else body.writeUInt32LE(Number(v)>>>0);}
    else {let n=t==='bool'?(v?1n:0n):BigInt(v);if(t.startsWith('sint'))n=(n<<1n)^(n>>63n);body=vint(n);}
    return Buffer.concat([vint((no<<3)|wire),body]);
  }
  decode(type,data,depth=0) {
    if(depth>24||data.length>MAX)throw Error('Invalid message');
    const fields=this.schema[full(type)];if(!fields)throw Error('Unknown message '+type);
    const b=Buffer.from(data),state={p:0},out={};
    while(state.p<b.length){const key=Number(readV(b,state)),no=key>>>3,wire=key&7;let raw;
      if(wire===0)raw=readV(b,state);
      else if(wire===1){if(state.p+8>b.length)throw Error('Truncated fixed64');raw=b.subarray(state.p,state.p+8);state.p+=8;}
      else if(wire===5){if(state.p+4>b.length)throw Error('Truncated fixed32');raw=b.subarray(state.p,state.p+4);state.p+=4;}
      else if(wire===2){const n=Number(readV(b,state));if(n>MAX||state.p+n>b.length)throw Error('Truncated bytes');raw=b.subarray(state.p,state.p+n);state.p+=n;}
      else throw Error('Unsupported wire type');
      const f=fields[no];if(!f)continue;const [name,t,label,mapKey]=f;
      if(label==='map'){const mapFields={1:['key',mapKey,'',''],2:['value',t,'','']};const temp='ica.proto.__map';const old=this.schema[temp];this.schema[temp]=mapFields;let item;try{item=this.decode(temp,raw,depth+1);}finally{if(old)this.schema[temp]=old;else delete this.schema[temp];}out[name]??={};if(item.key!=='__proto__')out[name][item.key]=item.value;continue;}
      const convert=x=>{if(this.schema[t])return this.decode(t,x,depth+1);if(t==='string')return x.toString('utf8');if(t==='bytes')return x;if(t==='double')return x.readDoubleLE();if(t==='float')return x.readFloatLE();if(t==='fixed64'||t==='sfixed64')return Number(x.readBigUInt64LE());if(t==='fixed32'||t==='sfixed32')return x.readUInt32LE();let n=BigInt(x);if(t.startsWith('sint'))n=(n>>1n)^-(n&1n);else if(t.startsWith('int'))n=BigInt.asIntN(t==='int32'?32:64,n);return t==='bool'?n!==0n:Number(n);};
      if(label==='repeated'&&wire===2&&!this.schema[t]&&!['string','bytes'].includes(t)){const packed={p:0};out[name]??=[];while(packed.p<raw.length)out[name].push(convert(readV(raw,packed)));}
      else {const value=convert(raw);if(label==='repeated'){out[name]??=[];out[name].push(value);}else out[name]=value;}
    }
    return out;
  }
}
