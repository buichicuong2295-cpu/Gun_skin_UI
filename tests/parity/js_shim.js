// Minimal cocos shim to run original client_master JS (GsnClient.js / NetworkProtocol.js) under node.
// Used to produce golden bytes for GDScript parity tests.
const fs = require("fs");
const path = require("path");
const vm = require("vm");

function makeClass() {
  function Class() {}
  Class.extend = function extend(props) {
    const _super = this.prototype;
    const proto = Object.create(_super);
    for (const name in props) {
      const fn = props[name];
      proto[name] = (typeof fn === "function" && typeof _super[name] === "function")
        ? (function (name, fn) {
            return function () {
              const tmp = this._super;
              this._super = _super[name];
              const ret = fn.apply(this, arguments);
              this._super = tmp;
              return ret;
            };
          })(name, fn)
        : fn;
    }
    function Sub() { if (this.ctor) this.ctor.apply(this, arguments); }
    Sub.prototype = proto;
    proto.constructor = Sub;
    Sub.extend = extend;
    return Sub;
  };
  return Class;
}

const ctx = {
  console, Int8Array, Uint8Array, ArrayBuffer, DataView, BigInt, Number, String, Math,
  escape, unescape, encodeURIComponent, decodeURIComponent,
  window: {},
  cc: {
    Class: makeClass(), log() {}, assert(c, m) { if (!c) throw new Error(m); },
    sys: { browserType: "chrome", BROWSER_TYPE_CHROME: "chrome", BROWSER_TYPE_FIREFOX: "firefox", BROWSER_TYPE_OPERA: "opera" },
  },
  fr: {},
};
vm.createContext(ctx);

const CM = path.resolve(__dirname, "../../../client_master");
function load(rel) {
  vm.runInContext(fs.readFileSync(path.join(CM, rel), "utf8"), ctx, { filename: rel });
}
load("frameworks/cocos2d-html5/extensions/baseframework/GsnClient.js");
load("src/network/NetworkProtocol.js");

module.exports = { ctx, load, run: (code) => vm.runInContext(code, ctx) };
