// Fish metadata for collision (POC): per FishType, the default-skin frame + spriteScale used by Fish.loadSprite.
// Original collision offset = sprite size * spriteScale * 0.5 (Fish.sizeCollision), broadphase radius = max(w,h) * spriteScale * 0.5.
// Static extraction (regex over class sources) — replaced in GĐ2 by real per-fish ports reading SpriteFrames.
// Output: assets/common/config/fish_meta.json {type: {cls, frame, spriteScale, w, h}}
// Usage: node tools/pipeline/gen_fish_meta.js [client_master_dir] [market]
const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const FISH_DIR = path.join(SRC, "src/game/room/logic/fish");

// --- FishType enum
const rc = fs.readFileSync(path.join(SRC, "src/game/room/RoomConstants.js"), "utf8");
const enumBody = rc.slice(rc.indexOf("var FishType = {"), rc.indexOf("};", rc.indexOf("var FishType = {")));
const FishType = {};
for (const m of enumBody.matchAll(/(\w+)\s*:\s*(-?\d+)/g)) FishType[m[1]] = +m[2];

// --- class sources (all fish files)
const files = [];
(function walk(d) {
	for (const f of fs.readdirSync(d)) {
		const p = path.join(d, f);
		if (fs.statSync(p).isDirectory()) walk(p);
		else if (f.endsWith(".js")) files.push(p);
	}
})(FISH_DIR);

const classes = {};
for (const f of files) {
	const src = fs.readFileSync(f, "utf8");
	const heads = [...src.matchAll(/^(?:var\s+)?(\w+)\s*=\s*([\w.]+)\.extend\(\{/gm)];
	heads.forEach((h, i) => {
		const body = src.slice(h.index, i + 1 < heads.length ? heads[i + 1].index : src.length);
		classes[h[1]] = { parent: h[2], body };
	});
}

function pick(body, re) {
	const m = re.exec(body);
	return m ? m[1] : undefined;
}

// default skin branch: "case ...SKIN_0:" or "default:" inside _initData; fall back to whole body
function defaultBranch(body) {
	const i = body.search(/case ItemConstants\.ITEM_ID\.\w+_SKIN_0\s*:/);
	if (i >= 0) return body.slice(i);
	const d = body.search(/default\s*:/);
	return d >= 0 ? body.slice(d) : body;
}

function info(name, seen = new Set()) {
	const c = classes[name];
	if (!c || seen.has(name)) return {};
	seen.add(name);
	const base = info(c.parent, seen);
	const br = defaultBranch(c.body);
	const anim = pick(br, /ANIMATION_FISH_NAME\s*=\s*"([^"]+)"/) || pick(c.body, /ANIMATION_FISH_NAME\s*[:=]\s*"([^"]+)"/);
	// "1 / 0.7" (Dragon, CaThanTai, Ga): the whole quotient, not the 1 in front of it
	const scaleExpr = pick(br, /spriteScale\s*=\s*([\d.]+(?:\s*\/\s*[\d.]+)?)/)
		|| pick(c.body, /spriteScale\s*[:=]\s*([\d.]+(?:\s*\/\s*[\d.]+)?)/);
	const scale = scaleExpr === undefined ? undefined : scaleExpr.split("/").map(Number).reduce((x, y) => x / y);
	const digits = pick(c.body, /this\._super\([^,()]+,\s*\d+,\s*(\d+)\)/);
	const sc = (k, dflt) => { const v = pick(c.body, new RegExp(`this\\.${k}\\s*=\\s*([\\d.]+)`)); return v !== undefined ? +v : base[k] ?? dflt; };
	return {
		defaultScale: sc("defaultScale", 0.9),
		minScale: sc("minScale", 0.9),
		maxScale: sc("maxScale", 1.25),
		anim: anim || base.anim,
		spriteScale: scale !== undefined ? +scale : base.spriteScale ?? 1,
		digits: digits !== undefined ? +digits : base.digits,
	};
}

// --- type -> class (FishManager.getFishClassByType)
const fm = fs.readFileSync(path.join(FISH_DIR, "FishManager.js"), "utf8");
const typeToClass = {};
for (const m of fm.matchAll(/((?:case FishType\.\w+:\s*)+)return (\w+);/g))
	for (const t of m[1].matchAll(/FishType\.(\w+)/g)) typeToClass[t[1]] = m[2];
// the Pegasus kinds come from Pegasus.getFishClass(type) (FishManager returns that call, not a class name)
const pgFile = path.join(FISH_DIR, "pegasus/Pegasus.js");
const pgSwitch = fs.existsSync(pgFile) && /Pegasus\.getFishClass\s*=\s*function[\s\S]*?\n\}/.exec(fs.readFileSync(pgFile, "utf8"));
if (pgSwitch)
	for (const m of pgSwitch[0].matchAll(/case FishType\.(\w+):\s*return (\w+);/g)) typeToClass[m[1]] = m[2];

// --- frame sizes from plists (market overrides common)
const frames = {};
function scanPlists(dir) {
	if (!fs.existsSync(dir)) return;
	for (const f of fs.readdirSync(dir)) {
		const p = path.join(dir, f);
		if (fs.statSync(p).isDirectory()) { scanPlists(p); continue; }
		if (!f.endsWith(".plist")) continue;
		const x = fs.readFileSync(p, "utf8");
		for (const m of x.matchAll(/<key>([^<]+\.png)<\/key>\s*<dict>([\s\S]*?)<\/dict>/g)) {
			const s = /<key>sourceSize<\/key>\s*<string>\{(\d+),(\d+)\}<\/string>/.exec(m[2]);
			if (s) frames[m[1]] = [+s[1], +s[2], path.relative(SRC, p).replace(/\\/g, "/")];
		}
	}
}
scanPlists(path.join(SRC, "res/texture"));
scanPlists(path.join(SRC, `res_${MARKET}/texture`));

const out = {};
const missing = [];
for (const [tname, cls] of Object.entries(typeToClass)) {
	const t = FishType[tname];
	const i = info(cls);
	let frame = null;
	if (i.anim) for (const d of [i.digits, 5, 4, 3, 2].filter((x) => x)) {
		const n = i.anim + "0".repeat(d) + ".png";
		if (frames[n]) { frame = n; break; }
	}
	if (!frame) { missing.push(`${tname}(${t}) ${cls} anim=${i.anim}`); continue; }
	const [w, h, sheet] = frames[frame];
	out[t] = { name: tname, cls, frame, sheet, spriteScale: i.spriteScale, w, h, defaultScale: i.defaultScale, minScale: i.minScale, maxScale: i.maxScale };
}
// RoomConstants.FISH_NOT_ROTATE / FISH_FLIP_X
const list = (name) => {
	const body = new RegExp(`RoomConstants\\.${name} = \\[([^\\]]*)\\]`).exec(rc)[1];
	return [...body.replace(/\/\/.*$/gm, "").matchAll(/-?\d+/g)].map((m) => +m[0]);
};
const notRotate = list("FISH_NOT_ROTATE");
const flipX = list("FISH_FLIP_X");
for (const t of Object.keys(out)) {
	out[t].notRotate = notRotate.includes(+t);
	out[t].flipX = flipX.includes(+t);
}

// bullets: Bullet.init radius = image height * getRadiusByBulletType(gunId), min 10; image = new_bullet_{gunId+1}.png
const bullets = {};
for (let id = 0; ; id++) {
	const f = frames[`new_bullet_${id + 1}.png`];
	if (!f) break;
	const k = [0, 1, 3, 4, 6].includes(id) ? 0.34 : id === 2 ? 0.28 : 0.3;
	bullets[id] = { frame: `new_bullet_${id + 1}.png`, sheet: f[2], h: f[1], radius: Math.max(10, f[1] * k) };
}

const dst = path.join(ROOT, "assets/common/config/fish_meta.json");
fs.writeFileSync(dst, JSON.stringify({ fish: out, bullet: bullets }, null, "\t") + "\n");
console.log(`bullets=${Object.keys(bullets).length} notRotate=${notRotate} flipX=${flipX}`);
console.log(`types=${Object.keys(typeToClass).length} resolved=${Object.keys(out).length} -> ${path.relative(ROOT, dst)}`);
for (const m of missing) console.log("MISSING", m);
