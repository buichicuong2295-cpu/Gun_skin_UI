// cc_sandbox — run client_master JS classes in a node vm with a tiny recording Cocos, and read back the node tree
// their constructors build (positions, scales, frames, texts...). Used by generators that turn class-built UI / data
// into JSON (gen_board_layout.js). Same idea as gen_fish_visual.js, with a real node tree.
//   const sb = require("./cc_sandbox")(SRC, MARKET);
//   sb.load([files]); const obj = sb.construct("game.FrogBoard"); sb.tree(obj._board)
const fs = require("fs");
const path = require("path");
const vm = require("vm");

module.exports = function createSandbox(SRC, MARKET) {
	// ---- sprite frames that exist (market overrides common) with sizes
	const frames = new Map();
	(function scan(dir) {
		if (!fs.existsSync(dir)) return;
		for (const f of fs.readdirSync(dir)) {
			const p = path.join(dir, f);
			if (fs.statSync(p).isDirectory()) { scan(p); continue; }
			if (!f.endsWith(".plist")) continue;
			const x = fs.readFileSync(p, "utf8");
			for (const m of x.matchAll(/<key>([^<]+\.png)<\/key>\s*<dict>([\s\S]*?)<\/dict>/g)) {
				const s = /<key>sourceSize<\/key>\s*<string>\{(\d+),(\d+)\}<\/string>/.exec(m[2]);
				frames.set(m[1], { w: s ? +s[1] : 0, h: s ? +s[2] : 0 });
			}
		}
	})(path.join(SRC, "res/texture"));
	(function scan(dir) {
		if (!fs.existsSync(dir)) return;
		for (const f of fs.readdirSync(dir)) {
			const p = path.join(dir, f);
			if (fs.statSync(p).isDirectory()) { scan(p); continue; }
			if (!f.endsWith(".plist")) continue;
			const x = fs.readFileSync(p, "utf8");
			for (const m of x.matchAll(/<key>([^<]+\.png)<\/key>\s*<dict>([\s\S]*?)<\/dict>/g)) {
				const s = /<key>sourceSize<\/key>\s*<string>\{(\d+),(\d+)\}<\/string>/.exec(m[2]);
				frames.set(m[1], { w: s ? +s[1] : 0, h: s ? +s[2] : 0 });
			}
		}
	})(path.join(SRC, `res_${MARKET}/texture`));

	// ---- universal stub
	const STUB = new Proxy(function () {}, {
		get: (t, k) => (k === Symbol.toPrimitive ? () => 0 : k === "then" ? undefined : k === "length" ? 0 : STUB),
		apply: () => STUB,
		construct: () => STUB,
	});

	// ---- cc.Class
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

	// ---- recording node: state + children; unknown Cocos-style methods are no-ops
	const METHOD_RE = /^(set|get|add|remove|run|stop|is|schedule|unschedule|retain|release|convert|enable|ignore|reorder|sort|pause|resume|cleanup|visit|draw|init|update|play|show|hide|clear|load|adapt)/;
	const fallback = new Proxy({}, {
		get(t, k) {
			if (typeof k === "symbol" || k === "then" || k === "constructor" || k.startsWith("__")) return undefined;
			if (k === "_super") return function () {};
			if (!METHOD_RE.test(k)) return undefined;
			return function () { if (k.startsWith("is")) return false; if (k.startsWith("get")) return 0; return STUB; };
		},
	});
	Object.setPrototypeOf(Class.prototype, fallback);
	const Node = Class.extend({
		ctor() {
			this.__kind = this.__kind || "node";
			this.__children = [];
			this.__parent = null;
			this.__s = { x: 0, y: 0, scaleX: 1, scaleY: 1, rotation: 0, visible: true, opacity: 255, z: 0, name: "",
				w: 0, h: 0, anchorX: 0.5, anchorY: 0.5, color: null };
		},
		addChild(c, z, name) {
			if (!c || c === STUB || !c.__s) return;
			if (c.__parent) c.__parent.__children = c.__parent.__children.filter((x) => x !== c);
			c.__parent = this;
			if (typeof z === "number") c.__s.z = z;
			if (typeof name === "string") c.__s.name = name;
			this.__children.push(c);
		},
		removeFromParent() { if (this.__parent) { this.__parent.__children = this.__parent.__children.filter((x) => x !== this); this.__parent = null; } },
		removeAllChildren() { this.__children = []; },
		// ccui.Widget.clone: same class + state, children cloned (not parented)
		clone() {
			const c = Object.create(Object.getPrototypeOf(this));
			for (const k of Object.keys(this)) c[k] = this[k];
			c.__s = JSON.parse(JSON.stringify(this.__s));
			c.__parent = null;
			c.__children = [];
			for (const ch of this.__children) { const cc_ = ch.clone ? ch.clone() : ch; cc_.__parent = c; c.__children.push(cc_); }
			return c;
		},
		getChildren() { return this.__children; },
		getChildByName(n) { return this.__children.find((c) => c.__s.name === n) || null; },
		getParent() { return this.__parent; },
		setName(n) { this.__s.name = n; }, getName() { return this.__s.name; },
		setPosition(a, b) { if (a && typeof a === "object") { this.__s.x = a.x; this.__s.y = a.y; } else { this.__s.x = a; this.__s.y = b; } },
		getPosition() { return { x: this.__s.x, y: this.__s.y }; },
		setPositionX(v) { this.__s.x = v; }, setPositionY(v) { this.__s.y = v; },
		getPositionX() { return this.__s.x; }, getPositionY() { return this.__s.y; },
		setScale(a, b) { this.__s.scaleX = a; this.__s.scaleY = b === undefined ? a : b; },
		setScaleX(v) { this.__s.scaleX = v; }, setScaleY(v) { this.__s.scaleY = v; },
		getScale() { return this.__s.scaleX; }, getScaleX() { return this.__s.scaleX; }, getScaleY() { return this.__s.scaleY; },
		setRotation(v) { this.__s.rotation = v; }, getRotation() { return this.__s.rotation; },
		setVisible(v) { this.__s.visible = !!v; }, isVisible() { return this.__s.visible; },
		setOpacity(v) { this.__s.opacity = v; }, getOpacity() { return this.__s.opacity; },
		setLocalZOrder(z) { this.__s.z = z; }, getLocalZOrder() { return this.__s.z; },
		setAnchorPoint(a, b) { if (a && typeof a === "object") { this.__s.anchorX = a.x; this.__s.anchorY = a.y; } else { this.__s.anchorX = a; this.__s.anchorY = b; } },
		setContentSize(a, b) { if (a && typeof a === "object") { this.__s.w = a.width; this.__s.h = a.height; } else { this.__s.w = a; this.__s.h = b; } },
		getContentSize() { return { width: this.__s.w, height: this.__s.h }; },
		setColor(c) { this.__s.color = c; }, setTextColor(c) { this.__s.color = c; },
		// actions are recorded (see ACTIONS below); stopAllActions forgets them like Cocos does
		runAction(a) { if (a && a.__action) { (this.__s.actions = this.__s.actions || []).push(a.toJSON()); } return a || STUB; },
		stopAllActions() { this.__s.actions = []; }, schedule() {}, scheduleOnce() {}, scheduleUpdate() {},
	});
	for (const [k, f] of [["x", "x"], ["y", "y"], ["width", "w"], ["height", "h"], ["rotation", "rotation"], ["visible", "visible"], ["opacity", "opacity"]])
		Object.defineProperty(Node.prototype, k, { get() { return this.__s[f]; }, set(v) { this.__s[f] = v; }, configurable: true });
	Object.defineProperty(Node.prototype, "scale", { get() { return this.__s.scaleX; }, set(v) { this.__s.scaleX = this.__s.scaleY = v; }, configurable: true });
	Object.defineProperty(Node.prototype, "scaleX", { get() { return this.__s.scaleX; }, set(v) { this.__s.scaleX = v; }, configurable: true });
	Object.defineProperty(Node.prototype, "scaleY", { get() { return this.__s.scaleY; }, set(v) { this.__s.scaleY = v; }, configurable: true });

	// image / sprite with a frame: content size = frame size
	const Image = Node.extend({
		ctor(frame) { this._super(); this.__kind = "image"; this.loadTexture(frame); },
		loadTexture(frame) { if (typeof frame === "string" && frame) { this.__s.frame = frame; const f = frames.get(frame); if (f) { this.__s.w = f.w; this.__s.h = f.h; } } },
		setSpriteFrame(f) { this.loadTexture(typeof f === "string" ? f : f && f.__frame); },
		initWithSpriteFrameName(f) { this.loadTexture(f); },
		getVirtualRendererSize() { return { width: this.__s.w, height: this.__s.h }; },
	});
	const Text = Node.extend({
		ctor(text, font, size) { this._super(); this.__kind = "text"; this.__s.text = text === undefined ? "" : String(text); this.__s.font = font; this.__s.fontSize = size || 20; this.__s.w = this.__s.text.length * this.__s.fontSize * 0.55; this.__s.h = this.__s.fontSize; },
		setString(s) { this.__s.text = String(s); this.__s.w = this.__s.text.length * this.__s.fontSize * 0.55; }, getString() { return this.__s.text; },
		setFontSize(s) { this.__s.fontSize = s; }, getFontSize() { return this.__s.fontSize; },
		setFontName(f) { this.__s.font = f; }, getFontName() { return this.__s.font; },
		enableOutline(c, s) { this.__s.outline = { color: c, size: s }; },
		enableShadow(c, o) { this.__s.shadow = { color: c, offset: o }; },
		disableEffect() { this.__s.outline = null; this.__s.shadow = null; },
		getVirtualRendererSize() { return { width: this.__s.w, height: this.__s.h }; },
		setTextAreaSize(s) { this.__s.area = s; },
	});
	const Button = Image.extend({ ctor(normal) { this._super(normal); this.__kind = "button"; } });
	const Spine = Node.extend({
		ctor(atlas) { this._super(); this.__kind = "spine"; this.__s.atlas = atlas; this.__s.anim = null; },
		setAnimation(track, name, loop) { this.__s.anim = { name, loop: !!loop }; },
		getAtlasFile() { return this.__s.atlas; },
		setSkin(name) { this.__s.skin = name; },
		setMix(a, b, d) { (this.__s.mixes = this.__s.mixes || []).push([a, b, d]); },
		setTimeScale(t) { this.__s.timeScale = t; },
		clearTrack() {}, setCompleteListener() {}, setEventListener() {},
	});

	// ---- recorded cc actions: plain data the Godot side replays (CCAction.gd)
	//   {type: "sequence"|"spawn", actions:[...]} {type: "repeat", times, action} {type: "repeatForever", action}
	//   {type: "moveTo"|"moveBy", d, x, y} {type: "rotateTo"|"rotateBy", d, angle} {type: "scaleTo"|"scaleBy", d, sx, sy}
	//   {type: "fadeTo", d, opacity} {type: "tintTo"|"tintBy", d, r, g, b} {type: "delay", d} {type: "animate", frames, delay, loops}
	//   {type: "call"|"remove"|"show"|"hide"}; any of them may carry ease: {name, rate}
	class Act {
		constructor(type, props) { this.__action = true; this.type = type; Object.assign(this, props); }
		repeatForever() { return new Act("repeatForever", { action: this }); }
		repeat(n) { return new Act("repeat", { action: this, times: n }); }
		easing(e) { if (e && e.__ease) this.ease = e.__ease; return this; }
		speed() { return this; } setTag(t) { this.tag = t; return this; } getTag() { return this.tag; }
		clone() { return this; } reverse() { return this; } setDuration(d) { this.d = d; }
		toJSON() {
			const o = {};
			for (const [k, v] of Object.entries(this)) {
				if (k === "__action") continue;
				o[k] = v && v.__action ? v.toJSON() : Array.isArray(v) ? v.map((x) => (x && x.__action ? x.toJSON() : x)) : v;
			}
			return o;
		}
	}
	const acts = (args) => [].concat(...args).filter((a) => a && a.__action);
	const pt = (a, b) => (a && typeof a === "object" ? { x: a.x, y: a.y } : { x: a, y: b });
	const mk = (f) => function () { return f.apply(null, arguments); };  // works with and without `new`
	const ease = (name) => mk((rate) => ({ __ease: { name, rate } }));
	const easeWrap = (name) => mk((a, rate) => (a && a.__action ? Object.assign(a, { ease: { name, rate } }) : a));
	const ACTIONS = {
		sequence: mk(function () { return new Act("sequence", { actions: acts(arguments) }); }),
		spawn: mk(function () { return new Act("spawn", { actions: acts(arguments) }); }),
		repeatForever: mk((a) => (a && a.__action ? a.repeatForever() : STUB)),
		repeat: mk((a, n) => (a && a.__action ? a.repeat(n) : STUB)),
		delayTime: mk((d) => new Act("delay", { d })),
		moveTo: mk((d, a, b) => new Act("moveTo", { d, ...pt(a, b) })),
		moveBy: mk((d, a, b) => new Act("moveBy", { d, ...pt(a, b) })),
		rotateTo: mk((d, angle) => new Act("rotateTo", { d, angle })),
		rotateBy: mk((d, angle) => new Act("rotateBy", { d, angle })),
		scaleTo: mk((d, sx, sy) => new Act("scaleTo", { d, sx, sy: sy === undefined ? sx : sy })),
		scaleBy: mk((d, sx, sy) => new Act("scaleBy", { d, sx, sy: sy === undefined ? sx : sy })),
		fadeTo: mk((d, opacity) => new Act("fadeTo", { d, opacity })),
		fadeIn: mk((d) => new Act("fadeTo", { d, opacity: 255 })),
		fadeOut: mk((d) => new Act("fadeTo", { d, opacity: 0 })),
		tintTo: mk((d, r, g, b) => new Act("tintTo", { d, r, g, b })),
		tintBy: mk((d, r, g, b) => new Act("tintBy", { d, r, g, b })),
		callFunc: mk(() => new Act("call", {})),
		removeSelf: mk(() => new Act("remove", {})),
		show: mk(() => new Act("show", {})), hide: mk(() => new Act("hide", {})),
		animate: mk((anim) => new Act("animate", anim && anim.__anim ? anim.__anim : { frames: [], delay: 0.1, loops: 1 })),
		Animation: mk((frames, delay, loops) => ({ __anim: { frames: (frames || []).map((f) => (f && f.__frame) || f).filter((f) => typeof f === "string"), delay: delay || 0, loops: loops || 1 } })),
	};
	for (const [k, f] of Object.entries(ACTIONS)) ACTIONS[k[0].toUpperCase() + k.slice(1)] = f;
	ACTIONS.DelayTime = ACTIONS.delayTime; ACTIONS.CallFunc = ACTIONS.callFunc; ACTIONS.RemoveSelf = ACTIONS.removeSelf;
	ACTIONS.FadeIn = ACTIONS.fadeIn; ACTIONS.FadeOut = ACTIONS.fadeOut; ACTIONS.Animate = ACTIONS.animate;
	for (const n of ["sineIn", "sineOut", "sineInOut", "exponentialIn", "exponentialOut", "exponentialInOut", "backIn", "backOut",
		"backInOut", "bounceIn", "bounceOut", "elasticIn", "elasticOut", "quadraticActionIn", "quadraticActionOut", "cubicActionIn",
		"cubicActionOut", "in", "out", "inOut"]) {
		const cap = n[0].toUpperCase() + n.slice(1);
		ACTIONS["ease" + cap] = ease(n);
		ACTIONS["Ease" + cap] = easeWrap(n);
	}
	// ActionUtils.spriteFramesAnim / frameByFrame (src/utils/ActionUtils.js)
	const actionUtils = {
		spriteFramesAnim(prefix, n, step, digits, delay, start) {
			step = isNaN(step) ? 1 : step; digits = isNaN(digits) ? 1 : digits; delay = isNaN(delay) ? 1 / 30 : delay; start = isNaN(start) ? 0 : start;
			const frames = [];
			for (let i = start; i < n; i += step) frames.push(prefix + String(i).padStart(digits, "0") + ".png");
			return new Act("animate", { frames, delay, loops: 1 });
		},
		frameByFrame(name, frames, delay, repeat) {
			const a = new Act("animate", { frames: (frames || []).filter((f) => typeof f === "string"), delay: delay === undefined ? 1 / 30 : delay, loops: repeat === undefined ? 1 : Math.max(repeat, 1) });
			return repeat < 0 ? a.repeatForever() : a;
		},
	};

	// ---- sandbox globals
	// cc.Layer content size = cc.winSize
	const Layer = Node.extend({ ctor() { this._super(); this.__kind = "layer"; this.__s.w = 640; this.__s.h = 1136; } });
	const cc = {
		...ACTIONS,
		Class, Node, Sprite: Image, Layer, LayerColor: Layer, Scene: Layer,
		LabelBMFont: Node.extend({ ctor(text, fnt) { this._super(); this.__kind = "bmfont"; this.__s.text = text; this.__s.fnt = fnt; }, setString(s) { this.__s.text = s; } }),
		p: (x, y) => ({ x: x || 0, y: y || 0 }), size: (w, h) => ({ width: w, height: h }),
		color: Object.assign((r, g, b, a) => (typeof r === "string" ? { hex: r } : { r, g, b, a }), { WHITE: { r: 255, g: 255, b: 255 }, BLACK: { r: 0, g: 0, b: 0 }, RED: { r: 255, g: 0, b: 0 }, GREEN: { r: 0, g: 255, b: 0 }, YELLOW: { r: 255, g: 255, b: 0 } }),
		sys: { isNative: true, isObjectValid: (o) => !!o && o !== STUB },
		winSize: { width: 640, height: 1136 },
		director: { getWinSize: () => ({ width: 640, height: 1136 }), getRunningScene: () => null },
		spriteFrameCache: { getSpriteFrame: (n) => (frames.has(n) ? { __frame: n } : null) },
		isFunction: (f) => typeof f === "function", isString: (s) => typeof s === "string", isNumber: (n) => typeof n === "number",
		pAdd: (a, b) => ({ x: a.x + b.x, y: a.y + b.y }), degreesToRadians: (d) => d * Math.PI / 180,
		TEXT_ALIGNMENT_CENTER: 1, TEXT_ALIGNMENT_LEFT: 0, TEXT_ALIGNMENT_RIGHT: 2, VERTICAL_TEXT_ALIGNMENT_CENTER: 1,
		log() {}, warn() {}, error() {},
	};
	const unknownCC = new Proxy(function () {}, {
		construct: () => new Node(),
		apply: () => STUB,
		get: (t, k) => (k === "extend" ? Node.extend.bind(Node) : k === "prototype" ? Node.prototype : STUB),
	});
	const ccProxy = new Proxy(cc, { get: (t, k) => (k in t ? t[k] : typeof k === "symbol" ? undefined : unknownCC) });
	const ccui = new Proxy({ ImageView: Image, Text, Button, Widget: Object.assign(Node.extend({}), { PLIST_TEXTURE: 1, LOCAL_TEXTURE: 0 }), Layout: Node },
		{ get: (t, k) => (k in t ? t[k] : unknownCC) });
	const mixin = (t, f) => {
		if (typeof t !== "function" || typeof f !== "function" || f === STUB || t === STUB) return;
		for (const k of Object.getOwnPropertyNames(f.prototype))
			if (k !== "constructor" && k !== "ctor" && !Object.prototype.hasOwnProperty.call(t.prototype, k)) t.prototype[k] = f.prototype[k];
	};
	const ctx = {
		console, Math, JSON, Object, Array, Map, Set, Number, String, parseInt, parseFloat, isNaN, Date, setTimeout: () => 0,
		cc: ccProxy, ccui,
		ck: { Spine: { create: (atlas) => new Spine(atlas) }, isValid: (o) => !!o && o !== STUB, extend: mixin },
		UIUtils: { getInstance: () => new Proxy({
			createImageView: (f) => new Image(f), createSpriteWithFrameName: (f) => new Image(f),
			createButton: (n) => new Button(n), createSpine: (atlas) => new Spine(atlas),
			loadTexture: (img, f) => { if (img && img.loadTexture) img.loadTexture(f); },
			setImageTexture: (img, f) => { if (img && img.loadTexture) img.loadTexture(f); },
			hasSpriteFrame: (f) => frames.has(f),
			getPositionByPercent: (parent, px, py) => {
				if (py === undefined) { py = px.y; px = px.x; }
				const s = parent && parent.getContentSize ? parent.getContentSize() : { width: 0, height: 0 };
				return { x: s.width * px, y: s.height * py };
			},
			setPositionByPercent(node, px, py) {
				if (!node || !node.getParent || !node.getParent()) return;
				node.setPosition(this.getPositionByPercent(node.getParent(), px, py));
			},
		}, { get: (t, k) => (k in t ? t[k] : () => STUB) }) },
		Utility: new Proxy({
			reloadImageTexture: (img, f) => { if (img && img.loadTexture) img.loadTexture(f); },
			setSpriteFrame: (s, f) => { if (s && s.loadTexture) s.loadTexture(f); },
			getDefaultFont: () => "font_default_bold", getNumberFont: () => "font_vn",
		}, { get: (t, k) => (k in t ? t[k] : () => STUB) }),
		fr: { Localization: { text: (k) => k } },
		ActionUtils: { getInstance: () => new Proxy(actionUtils, { get: (t, k) => (k in t ? t[k] : () => STUB) }) },
		meow: new Proxy({ cc: new Proxy({ extend: mixin }, { get: (t, k) => (k in t ? t[k] : () => STUB) }) }, { get: (t, k) => (k in t ? t[k] : STUB) }),
		Avatar: Object.assign(Node.extend({
			ctor(url, type) { this._super(); this.__kind = "avatar"; this.__s.avatarType = type === undefined ? 1 : type; this.__s.borderVisible = true; },
			adaptWithSize(w, h) { if (w && typeof w === "object") { this.__s.w = w.width; this.__s.h = w.height; } else { this.__s.w = w; this.__s.h = h; } },
			setBorderVisible(v) { this.__s.borderVisible = !!v; },
		}), { AVATAR_TYPE_CIRCLE: 1, AVATAR_TYPE_SQUARE: 2 }),
	};
	// gc market checks: this market only (gc.isvn() etc.), everything else false
	ctx.gc = new Proxy({ ORIGINAL_MARKET: MARKET, DEFAULT_LANGUAGE: MARKET }, {
		get: (t, k) => (k in t ? t[k] : typeof k === "string" && /^is/.test(k) ? () => k === "is" + MARKET : STUB),
	});
	ctx.window = ctx;
	vm.createContext(ctx);

	function run(code, file) {
		for (let tries = 0; tries < 300; tries++) {
			try { vm.runInContext(code, ctx, { filename: file, timeout: 5000 }); return true; }
			catch (e) {
				const m = /^(\w+) is not defined/.exec(e.message);
				if (m) { ctx[m[1]] = STUB; continue; }
				return e;
			}
		}
		return false;
	}
	const topLevel = (code) => code.replace(/^(?:var|let|const)\s+(\w+)\s*=/gm, "this.$1 =");

	return {
		ctx, STUB, frames, Node,
		/** load the real `res` table */
		loadRes() {
			const js = fs.readFileSync(path.join(SRC, "src/resource.js"), "utf8");
			const start = js.indexOf("var res = {");
			let depth = 0, end = -1;
			for (let k = js.indexOf("{", start); k < js.length; k++) {
				if (js[k] === "{") depth++; else if (js[k] === "}" && --depth === 0) { end = k + 1; break; }
			}
			ctx.res = vm.runInContext("(" + js.slice(js.indexOf("{", start), end) + ")", ctx);
		},
		/** run files (paths relative to SRC), twice: classes extended before their parent existed get the real one */
		load(files) {
			const codes = files.map((f) => [f, topLevel(fs.readFileSync(path.join(SRC, f), "utf8"))]);
			const fails = [];
			for (let pass = 0; pass < 2; pass++) for (const [f, c] of codes) { const r = run(c, f); if (r !== true && pass === 1) fails.push(`${f}: ${r && r.message}`); }
			return fails;
		},
		run,
		/** new <expr>() inside the sandbox; unknown globals met at runtime become stubs */
		construct(expr, args = "") {
			let err;
			for (let tries = 0; tries < 50; tries++) {
				try { return vm.runInContext(`new ${expr}(${args})`, ctx, { timeout: 2000 }); }
				catch (e) { err = e; const m = /^(\w+) is not defined/.exec(e.message); if (!m) break; ctx[m[1]] = STUB; }
			}
			throw err;
		},
		/** tag every node held in a field of `obj` with that field name (role), for the reader of the tree */
		tagFields(obj) {
			const seen = new Set();
			let o = obj;
			for (const k of Object.keys(obj).concat(Object.keys(Object.getPrototypeOf(obj)))) {
				const v = obj[k];
				if (v && v.__s && !v.__s.role && !seen.has(v)) { v.__s.role = k; seen.add(v); }
			}
		},
		/** node -> plain tree */
		tree(node) {
			const walk = (n) => {
				if (!n || !n.__s) return null;
				const s = { kind: n.__kind, ...n.__s };
				for (const k of Object.keys(s)) if (s[k] === STUB || typeof s[k] === "function") delete s[k];
				if (s.color && s.color.r === undefined && !s.color.hex) s.color = null;
				if (s.outline && s.outline.color === STUB) s.outline = null;
				const kids = n.__children.map(walk).filter(Boolean);
				if (kids.length) s.children = kids;
				return s;
			};
			return walk(node);
		},
		listFiles(dirRel) {
			const out = [];
			(function walk(d) { for (const f of fs.readdirSync(d)) { const p = path.join(d, f); if (fs.statSync(p).isDirectory()) walk(p); else if (f.endsWith(".js")) out.push(path.relative(SRC, p).replace(/\\/g, "/")); } })(path.join(SRC, dirRel));
			return out;
		},
	};
};
