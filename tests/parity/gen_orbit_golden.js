// Golden fish positions for tests/parity/test_orbit.gd, using the ORIGINAL OrbitConfig.js and the
// setPath/updateClock/transformPoint bodies extracted verbatim from Fish.js.
// Run: node tests/parity/gen_orbit_golden.js
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const CM = path.resolve(__dirname, "../../../client_master");

const VISIBLE = { width: 640, height: 1136 };
const ctx = {
  console, Math, DataView, Uint8Array,
  md5: (s) => s,
  gc: { LOOP_PER_SECOND: 30, loadOrbitDone: {} },
  res: { orbit_bin: "orbit_new.bin" },
  cc: {
    visibleRect: VISIBLE, winSize: VISIBLE,
    p: (x, y) => ({ x, y }),
    rect: function (x, y, w, h) { return { x, y, width: w, height: h }; },
    rectGetMidX: (r) => r.x + r.width / 2, rectGetMidY: (r) => r.y + r.height / 2,
    pAdd: (a, b) => ({ x: a.x + b.x, y: a.y + b.y }), pSub: (a, b) => ({ x: a.x - b.x, y: a.y - b.y }),
    pRotateByAngle: (v, pivot, angle) => {
      const r = { x: v.x - pivot.x, y: v.y - pivot.y }, c = Math.cos(angle), s = Math.sin(angle), t = r.x;
      return { x: t * c - r.y * s + pivot.x, y: t * s + r.y * c + pivot.y };
    },
    degreesToRadians: (d) => d * Math.PI / 180, radiansToDegrees: (r) => r * 180 / Math.PI,
    path: { basename: (p) => p },
    sys: { isNative: true },
  },
};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(CM, "src/config/OrbitConfig.js"), "utf8"), ctx);
vm.runInContext(fs.readFileSync(path.join(CM, "src/game/room/logic/fish/FishData.js"), "utf8").match(/var OrbitTransform = \{[\s\S]*?\};/)[0], ctx);

// extract "name: function (...) {...}" bodies from Fish.js (first class in the file)
const fishSrc = fs.readFileSync(path.join(CM, "src/game/room/logic/fish/Fish.js"), "utf8");
function extract(name) {
  const start = fishSrc.indexOf(name + ": function");
  let i = fishSrc.indexOf("{", start), depth = 0;
  for (let j = i; j < fishSrc.length; j++) {
    if (fishSrc[j] === "{") depth++;
    else if (fishSrc[j] === "}" && --depth === 0) return fishSrc.slice(fishSrc.indexOf("function", start), j + 1);
  }
}
const methods = ["setPath", "updateClock", "transformPoint"].map((n) => n + ": " + extract(n)).join(",\n");
vm.runInContext(`
var FishManager = { currentTime: 0 };
var FishType = {};
var FishProto = {
  ${methods},
  stopAllActions() {}, setFlipX() {}, setRotation(r) { this.rot = r; },
  setPos(p) { this.posX = p.x; this.posY = p.y; }, getPosition() { return { x: this.posX, y: this.posY }; },
  setPositionAfterDone() { this.posX = -2000; this.posY = -2000; }, disappear() {},
};
function makeFish(tr) {
  var f = Object.create(FishProto);
  f.transform = tr; f.posX = 0; f.posY = 0; f.rot = 0; f.isDead = false; f.blockMove = false; f.spriteShadow = null;
  return f;
}`, ctx);

const bin = fs.readFileSync(path.join(CM, "res/config/common/orbit_new.bin"));
ctx.__bin = new Uint8Array(bin);
vm.runInContext("OrbitConfig.loadOrbitBinary(__bin)", ctx);

const T = ctx.OrbitTransform;
const cases = [
  { orbit: 1, tr: { transformType: T.TRANSFORM_NONE, angle: 0, translate: { x: 0, y: 0 }, center: 0 }, moved: 0 },
  { orbit: 5, tr: { transformType: T.TRANSFORM_FLIP_X, angle: 0, translate: { x: 0, y: 0 }, center: -1 }, moved: 1.25 },
  { orbit: 12, tr: { transformType: T.TRANSFORM_ROTATE | T.TRANSFORM_TRANSLATE, angle: 37.5, translate: { x: 40, y: -25 }, center: 3 }, moved: 0.4 },
  { orbit: 107, tr: { transformType: T.TRANSFORM_FLIP_XY | T.TRANSFORM_ROTATE, angle: -120, translate: { x: 0, y: 0 }, center: -1 }, moved: 2 },
  { orbit: 1001, tr: { transformType: T.TRANSFORM_NONE, angle: 0, translate: { x: 0, y: 0 }, center: 0 }, moved: 0 },
];
const ids = Object.keys(ctx.OrbitConfig.orbitList).map(Number);
const out = { orbitCount: ids.length, samples: {}, cases: [] };
for (const id of [1, 5, 12, 107, 1001]) {
  const pts = ctx.OrbitConfig.orbitList[id];
  out.samples[id] = { len: pts.length, first: pts[0], mid: pts[pts.length >> 1], center: ctx.OrbitConfig.orbitCenterList[id] };
}
for (const c of cases) {
  ctx.__c = c;
  const trace = vm.runInContext(`(function () {
    var c = __c, tr = JSON.parse(JSON.stringify(c.tr)); tr.centerPoint = { x: 0, y: 0 };
    var f = makeFish(tr), now = 10, steps = [];
    FishManager.currentTime = now;
    f.setPath(OrbitConfig.getOrbitById(c.orbit), c.moved);
    steps.push([now, f.posX, f.posY, f.rot]);
    for (var k = 0; k < 400; k++) {            // irregular frame times
      now += (k % 3 === 0) ? 1 / 60 : (k % 3 === 1 ? 1 / 45 : 1 / 90);
      FishManager.currentTime = now;
      f.updateClock();
      if (k % 7 === 0) steps.push([now, f.posX, f.posY, f.rot]);
    }
    return { steps: steps, done: !!f.isMovingDone };
  })()`, ctx);
  out.cases.push(Object.assign({}, c, trace));
}
console.log(JSON.stringify(out));
