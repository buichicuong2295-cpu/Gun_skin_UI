// assets/common/config/fish_visual.json — what each fish class (default skin) shows, captured by RUNNING the JS fish
// classes (src/game/room/logic/fish/**) in a sandbox with recording stubs instead of re-reading 70 classes by hand.
// Per FishType: spine skin (atlas + the calls _adjustSpine makes on it) or frame animation (frame names, fps),
// spriteFish calls (scale / position / flip), spriteScale. Unknown globals become a no-op stub.
// Usage: node tools/pipeline/gen_fish_visual.js [client_master_dir] [market]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const FISH_DIR = path.join(SRC, "src/game/room/logic/fish");

// ---- sprite frames that exist (market overrides common), with their sizes
const frames = new Map();
function scanPlists(dir) {
	if (!fs.existsSync(dir)) return;
	for (const f of fs.readdirSync(dir)) {
		const p = path.join(dir, f);
		if (fs.statSync(p).isDirectory()) { scanPlists(p); continue; }
		if (!f.endsWith(".plist")) continue;
		const x = fs.readFileSync(p, "utf8");
		for (const m of x.matchAll(/<key>([^<]+\.png)<\/key>\s*<dict>([\s\S]*?)<\/dict>/g)) {
			const s = /<key>sourceSize<\/key>\s*<string>\{(\d+),(\d+)\}<\/string>/.exec(m[2]);
			frames.set(m[1], { w: s ? +s[1] : 0, h: s ? +s[2] : 0, sheet: path.relative(SRC, p).replace(/\\/g, "/") });
		}
	}
}
scanPlists(path.join(SRC, "res/texture"));
scanPlists(path.join(SRC, `res_${MARKET}/texture`));

// ---- universal stub: any property / call / new gives the stub back
const STUB = new Proxy(function () {}, {
	get: (t, k) => (k === Symbol.toPrimitive ? () => 0 : k === "then" ? undefined : k === "length" ? 0 : STUB),
	apply: () => STUB,
	construct: () => STUB,
});

// ---- recording objects (sprites, spine): keep the transform they end up with, remember the other calls
const STATE_KEYS = ["x", "y", "rotation", "scaleX", "scaleY", "opacity", "visible", "flippedX", "flippedY"];
function recorder(kind, extra = {}) {
	const r = Object.assign({ __kind: kind, __ops: [], x: 0, y: 0, rotation: 0, scaleX: 1, scaleY: 1, opacity: 255, visible: true, flippedX: false, flippedY: false, anim: null }, extra);
	const setters = {
		setPosition: (a, b) => { if (a && typeof a === "object") { r.x = a.x; r.y = a.y; } else { r.x = a; r.y = b; } },
		setPositionX: (v) => { r.x = v; }, setPositionY: (v) => { r.y = v; },
		setRotation: (v) => { r.rotation = v; }, setRotationX: (v) => { r.rotation = v; },
		setScale: (a, b) => { r.scaleX = a; r.scaleY = b === undefined ? a : b; },
		setScaleX: (v) => { r.scaleX = v; }, setScaleY: (v) => { r.scaleY = v; },
		setOpacity: (v) => { r.opacity = v; }, setVisible: (v) => { r.visible = v; },
		setFlippedX: (v) => { r.flippedX = v; }, setFlippedY: (v) => { r.flippedY = v; },
		setAnimation: (track, name, loop) => { r.anim = { name, loop: !!loop }; },
		setTimeScale: (v) => { r.timeScale = v; },
		setSkin: (v) => { r.skin = v; },
	};
	const getters = { getPosition: () => ({ x: r.x, y: r.y }), getPositionX: () => r.x, getPositionY: () => r.y,
		getRotation: () => r.rotation, getScale: () => r.scaleX, getScaleX: () => r.scaleX, getScaleY: () => r.scaleY,
		getOpacity: () => r.opacity, isVisible: () => r.visible, getAtlasFile: () => r.atlas,
		getContentSize: () => { const f = frames.get(r.__frame); return { width: f?.w ?? 0, height: f?.h ?? 0 }; } };
	return new Proxy(r, {
		get(t, k) {
			if (typeof k === "symbol" || k === "then") return undefined;
			if (k === "scale") return t.scaleX;
			if (k === "width" || k === "height") return frames.get(t.__frame)?.[k === "width" ? "w" : "h"] ?? 0;
			if (k in t) return t[k];
			if (getters[k]) return getters[k];
			if (setters[k]) return (...a) => { setters[k](...a); };
			return (...a) => { t.__ops.push([k, a.map(plain)]); if (k.startsWith("is")) return false; return STUB; };
		},
		set(t, k, v) {
			if (k === "scale") { t.scaleX = t.scaleY = v; return true; }
			t[k] = v;
			return true;
		},
	});
}
const stateOf = (r) => ({ x: r.x, y: r.y, rotation: r.rotation, scaleX: r.scaleX, scaleY: r.scaleY, opacity: r.opacity,
	visible: r.visible, flippedX: r.flippedX, anim: r.anim, timeScale: r.timeScale, ...(r.skin ? { skin: r.skin } : {}) });
function plain(v) {
	if (v === STUB) return null;
	if (v && typeof v === "object") {
		if (v.__kind) return `<${v.__kind}>`;
		if ("x" in v && "y" in v) return { x: v.x, y: v.y };
		if ("r" in v && "g" in v) return { r: v.r, g: v.g, b: v.b };
	}
	return typeof v === "function" ? null : v;
}

// ---- cc.Class (John Resig style, as in cocos2d-html5)
let initializing = false;
const fnTest = /\b_super\b/;
function Class() {}
Class.extend = function (props) {
	const _super = this.prototype;
	initializing = true;
	const proto = new this();
	initializing = false;
	for (const name of Object.keys(props)) {
		const d = Object.getOwnPropertyDescriptor(props, name);
		if (d.get || d.set) { Object.defineProperty(proto, name, d); continue; }
		const v = props[name];
		proto[name] = typeof v === "function" && typeof _super[name] === "function" && fnTest.test(v)
			? (function (fn, sup) { return function () { const tmp = this._super; this._super = sup; try { return fn.apply(this, arguments); } finally { this._super = tmp; } }; })(v, _super[name])
			: v;
	}
	function C() { if (!initializing && this.ctor) this.ctor.apply(this, arguments); }
	C.prototype = proto;
	C.prototype.constructor = C;
	C.extend = Class.extend;
	return C;
};
// node methods that are not defined: record on the instance
const nodeMethods = new Proxy({}, {
	get(t, k) {
		if (typeof k === "symbol" || k === "then" || k === "constructor" || k.startsWith("__")) return undefined;
		if (k === "_super") return function () {};
		// only Cocos-style method names are methods; any other unknown name is an unset field
		if (!/^(set|get|add|remove|run|stop|is|schedule|unschedule|retain|release|convert|enable|ignore|reorder|sort|pause|resume|cleanup|visit|draw|init|update|play|show|hide|clear)/.test(k)) return undefined;
		return function (...a) {
			(this.__ops || (this.__ops = [])).push([k, a.map(plain)]);
			if (k === "getContentSize") return { width: 0, height: 0 };
			if (k === "getPosition") return { x: 0, y: 0 };
			if (k.startsWith("getScale")) return 1;
			if (k.startsWith("is")) return false;
			if (k === "getChildByName" || k === "getParent") return null;
			return STUB;
		};
	},
});
Object.setPrototypeOf(Class.prototype, nodeMethods);
const NodeBase = Class.extend({ ctor() {} });

// ---- sandbox globals
const ctx = {
	console, Math, JSON, Object, Array, Map, Set, Number, String, parseInt, parseFloat, isNaN, Date,
	cc: {
		Class, Node: NodeBase, Sprite: NodeBase, Layer: NodeBase, LayerColor: NodeBase, ParticleSystem: NodeBase,
		p: (x, y) => ({ x: x || 0, y: y || 0 }), size: (w, h) => ({ width: w, height: h }),
		color: Object.assign((r, g, b, a) => ({ r, g, b, a }), { WHITE: { r: 255, g: 255, b: 255 }, BLACK: { r: 0, g: 0, b: 0 }, RED: { r: 255, g: 0, b: 0 }, GREEN: { r: 0, g: 255, b: 0 }, YELLOW: { r: 255, g: 255, b: 0 } }),
		sys: { isNative: true, isObjectValid: (o) => !!o && o !== STUB },
		spriteFrameCache: { getSpriteFrame: (n) => (frames.has(n) ? { __frame: n } : null) },
		isFunction: (f) => typeof f === "function", isString: (s) => typeof s === "string", isNumber: (n) => typeof n === "number",
		pAdd: (a, b) => ({ x: a.x + b.x, y: a.y + b.y }), degreesToRadians: (d) => d * Math.PI / 180,
		log() {}, warn() {}, error() {},
	},
	ck: { Spine: { create: (atlas) => { if (process.env.FISH_DEBUG && typeof atlas !== "string") console.log("SPINE CREATE non-string from", new Error().stack.split("\n").slice(2, 4).join(" / ")); return recorder("spine", { atlas }); } }, isValid: (o) => !!o && o !== STUB },
	UIUtils: { getInstance: () => new Proxy({}, { get: (t, k) => (k === "createSpriteWithFrameName" ? (f) => recorder("sprite", { __frame: f }) : k === "createImageView" ? (f) => recorder("image", { __frame: f }) : () => STUB) }) },
	Utility: new Proxy({}, { get: (t, k) => (k === "setSpriteFrame" ? (s, f) => { if (s && s.__ops) { s.__frame = f; s.__ops.push(["setSpriteFrame", [f]]); } } : () => STUB) }),
	RoomModule: { getInstance: () => new Proxy({}, { get: () => () => undefined }) },
};
// cc.X not listed above: `new cc.X()` gives a recording node, cc.x() gives the stub
const unknownCC = new Proxy(function () {}, {
	construct: () => new NodeBase(),
	apply: () => STUB,
	get: (t, k) => (k === "extend" ? NodeBase.extend.bind(NodeBase) : k === "prototype" ? NodeBase.prototype : STUB),
});
ctx.cc = new Proxy(ctx.cc, { get: (t, k) => (k in t ? t[k] : typeof k === "symbol" ? undefined : unknownCC) });
// ck.extend / meow.cc.extend(target, behavior): mix the behaviour's methods into the class
const mixin = (t, f) => {
	if (typeof t !== "function" || typeof f !== "function" || f === STUB || t === STUB) return;
	for (const k of Object.getOwnPropertyNames(f.prototype))
		if (k !== "constructor" && k !== "ctor" && !Object.prototype.hasOwnProperty.call(t.prototype, k)) t.prototype[k] = f.prototype[k];
};
ctx.ck.extend = mixin;
ctx.meow = new Proxy({ cc: new Proxy({ extend: mixin }, { get: (t, k) => (k in t ? t[k] : STUB) }) }, { get: (t, k) => (k in t ? t[k] : STUB) });
ctx.window = ctx;
vm.createContext(ctx);

function run(code, file) {
	for (let tries = 0; tries < 200; tries++) {
		try { vm.runInContext(code, ctx, { filename: file }); return true; }
		catch (e) {
			const m = /^(\w+) is not defined/.exec(e.message);
			if (m) { ctx[m[1]] = STUB; continue; }
			return e;
		}
	}
	return false;
}
// real data the fish read
const resJs = fs.readFileSync(path.join(SRC, "src/resource.js"), "utf8");
const resStart = resJs.indexOf("var res = {");
let depth = 0, resEnd = -1;
for (let k = resJs.indexOf("{", resStart); k < resJs.length; k++) {
	if (resJs[k] === "{") depth++; else if (resJs[k] === "}" && --depth === 0) { resEnd = k + 1; break; }
}
ctx.res = vm.runInContext("(" + resJs.slice(resJs.indexOf("{", resStart), resEnd) + ")", ctx);
run(fs.readFileSync(path.join(SRC, "src/game/room/RoomConstants.js"), "utf8") + "\n;this.FishType = FishType; this.RoomConstants = RoomConstants; this.BUFF_ID = BUFF_ID;", "RoomConstants.js");
run(fs.readFileSync(path.join(SRC, "src/game/item/ItemConstants.js"), "utf8") + "\n;this.ItemConstants = ItemConstants;", "ItemConstants.js");

// fish sources: load until no file fails because of a missing parent class
const files = [];
(function walk(d) { for (const f of fs.readdirSync(d)) { const p = path.join(d, f); if (fs.statSync(p).isDirectory()) walk(p); else if (f.endsWith(".js")) files.push(p); } })(FISH_DIR);
let pending = files.map((f) => ({ f, code: fs.readFileSync(f, "utf8").replace(/^(?:var|let|const)\s+(\w+)\s*=/gm, "this.$1 =") }));  // top-level declarations only (column 0)
for (let pass = 0; pass < 6 && pending.length; pass++) {
	const next = [];
	for (const p of pending) { const r = run(p.code, p.f); if (r !== true) next.push({ ...p, err: r }); }
	pending = next;
}
for (const p of pending) console.log("LOAD FAIL", path.relative(SRC, p.f), p.err && p.err.message);
// files that ran before their parent class existed extended the stub: run everything once more, all classes exist now
for (const f of files) run(fs.readFileSync(f, "utf8").replace(/^(?:var|let|const)\s+(\w+)\s*=/gm, "this.$1 ="), f);

// type -> class (FishManager.getFishClassByType)
const fm = fs.readFileSync(path.join(FISH_DIR, "FishManager.js"), "utf8");
const typeToClass = {};
for (const m of fm.matchAll(/((?:case FishType\.\w+:\s*)+)return (\w+);/g))
	for (const t of m[1].matchAll(/FishType\.(\w+)/g)) typeToClass[t[1]] = m[2];
// the Pegasus kinds come from Pegasus.getFishClass(type) (FishManager returns that call, not a class name)
const pg = fs.readFileSync(path.join(FISH_DIR, "pegasus/Pegasus.js"), "utf8");
const pgSwitch = /Pegasus\.getFishClass\s*=\s*function[\s\S]*?\n\}/.exec(pg);
if (pgSwitch)
	for (const m of pgSwitch[0].matchAll(/case FishType\.(\w+):\s*return (\w+);/g)) typeToClass[m[1]] = m[2];

// fish skin items (items_config FISH_SKIN): type -> skin ids; each skin is captured with `new C(skinId)`
const itemsConfig = JSON.parse(fs.readFileSync(path.join(ROOT, "assets/common/config/common/items_config.json"), "utf8"));
const skinsByType = {};
for (const it of itemsConfig.items || [])
	if (it.category === "FISH_SKIN") (skinsByType[it.fishType] = skinsByType[it.fishType] || []).push(it.id);
// ItemUtils.getFishSkinAtlasFile: the skin's spine file from the item config
const skinSpine = new Map((itemsConfig.items || []).filter((it) => it.spine).map((it) => [it.id, it.spine]));
ctx.ItemUtils = new Proxy({ getFishSkinAtlasFile: (id) => (skinSpine.has(id) ? ctx.res.spine.fish_atlas_folder + skinSpine.get(id) : null) },
	{ get: (t, k) => (k in t ? t[k] : STUB) });

function capture(C, skinId) {
	let fish, err;
	for (let tries = 0; tries < 50; tries++) {
		try {
			// inside the sandbox with a time limit: some constructors loop on stub values
			ctx.__C = C;
			ctx.__skin = skinId;
			fish = vm.runInContext("new __C(__skin)", ctx, { timeout: 2000 });
			err = null;
			break;
		}
		catch (e) {
			err = e;
			const m = /^(\w+) is not defined/.exec(e.message);
			if (!m) break;
			ctx[m[1]] = STUB;  // a global the constructor reads at runtime
		}
	}
	if (err) return { err };
	// FishWithSpineSkin keeps it in spineSkin, SpineFish in spine
	const spine = [fish.spineSkin, fish.spine].find((x) => x && x.__kind === "spine") || null;
	const sprite = fish.spriteFish && fish.spriteFish.__kind ? fish.spriteFish : null;
	const listFrames = (fish.listFrames || []).map((f) => f && f.__frame).filter(Boolean);
	const v = {
		spriteScale: fish.spriteScale,
		fps: fish.ANIMATION_FRAME_PER_SECOND,
		factorSpeedAnim: fish.FACTOR_SPEED_ANIM,
		frames: listFrames,
		sheet: (listFrames.length ? frames.get(listFrames[0])?.sheet : sprite && frames.get(sprite.__frame)?.sheet) || null,
		sprite: sprite ? stateOf(sprite) : null,
	};
	if (spine && typeof spine.atlas !== "string") { v.spineMissing = true; }
	else if (spine) {
		v.spine = {
			atlas: path.relative(path.join(SRC, "res"), path.join(SRC, "res", spine.atlas)).replace(/\\/g, "/").replace(/^\.\.\/res_\w+\//, ""),
			...stateOf(spine),
		};
	}
	return { v };
}

const out = {};
const fails = [];
let nSkins = 0;
for (const [tname, cls] of Object.entries(typeToClass)) {
	const C = ctx[cls];
	const type = ctx.FishType[tname];
	if (typeof C !== "function" || C === STUB) { fails.push(`${tname}: class ${cls} not loaded`); continue; }
	const r = capture(C, undefined);
	if (r.err) { fails.push(`${tname}: ${r.err.message.split("\n")[0]}`); continue; }
	const v = { name: tname, cls, ...r.v };
	// a skin that looks like the default one is left out (the fish falls back to the default visual)
	const def = JSON.stringify(r.v);
	for (const id of skinsByType[type] || []) {
		const rs = capture(C, id);
		if (rs.err) { fails.push(`${tname} skin ${id}: ${rs.err.message.split("\n")[0]}`); continue; }
		if (JSON.stringify(rs.v) === def) continue;
		(v.skins = v.skins || {})[id] = rs.v;
		nSkins++;
	}
	out[type] = v;
}
const dst = path.join(ROOT, "assets/common/config/fish_visual.json");
fs.writeFileSync(dst, JSON.stringify(out, null, "\t") + "\n");
const nSpine = Object.values(out).filter((v) => v.spine).length;
console.log(`fish types=${Object.keys(typeToClass).length} captured=${Object.keys(out).length} spine=${nSpine} skins=${nSkins} -> ${path.relative(ROOT, dst)}`);
for (const f of fails) console.log("FAIL", f);
