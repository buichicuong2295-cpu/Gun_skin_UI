// Golden bytes for tests/parity/test_packet_codec.gd. Run: node tests/parity/gen_packet_golden.js
const { run } = require("./js_shim");
const out = {};

// Out: packet with every field type, using original NetworkRequest
out.request = run(`
  var R = NetworkRequest.extend({
    writeData: function () {
      this.putByte(-5); this.putBool(true); this.putShort(-1234); this.putUnsignedShort(60000);
      this.putInt(-123456789); this.putInt(2147483647); this.putLong(1234567890123); this.putDouble(-3.5);
      this.putString("Cá vàng ✓"); this.putString("");
    }
  });
  var r = new R(); r.setCmdId(1007); r.setControllerId(1); r.putData();
  Array.from(r.getData()).map(function (b) { return b & 255; });
`);

// In: parse a body (controllerId, cmdId, error, payload) with original NetworkResponse
const body = [1, 0x03, 0xEF, 0, 0xFB, 1, 0xFB, 0x2E, 0xEA, 0x60, 0xF8, 0xA4, 0x32, 0xEB, 0x7F, 0xFF, 0xFF, 0xFF];
run(`var __body = new Int8Array(${JSON.stringify(body)});`);
const dbl = Buffer.alloc(8); dbl.writeDoubleBE(98765.25);
const str = Buffer.from("Nemo ✓", "utf8");
const full = body.concat(Array.from(dbl), [str.length >> 8, str.length & 255], Array.from(str));
out.response_body = full;
out.response_values = run(`
  var P = NetworkResponse.extend({
    readData: function () {
      this.v = [this.getByte(), this.getBool(), this.getShort(), this.getUnsignedShort(), this.getInt(), this.getInt(), this.getLong(), this.getString()];
    }
  });
  var p = new P(new Int8Array(${JSON.stringify(full)}));
  [p.getControllerId(), p.getCmdId(), p.getError()].concat(p.v);
`);

console.log(JSON.stringify(out));
