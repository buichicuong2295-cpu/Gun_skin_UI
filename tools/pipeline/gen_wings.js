// assets/common/config/wing_layout.json — the node tree (+ recorded cc actions) of every wing item, built by running
// src/game/room/logic/Wing.js + wings/*.js in cc_sandbox: Wings.create(id) (the wings on the seat) and
// WingEffectShow.create(id) (the unfold animation some wings play first). Wings.gd rebuilds them.
// Usage: node tools/pipeline/gen_wings.js [client_master_dir] [market]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const sb = require("./cc_sandbox")(SRC, MARKET);

sb.loadRes();
const fails = sb.load(["src/game/room/RoomConstants.js", "src/game/item/ItemConstants.js", "src/game/room/logic/Wing.js",
	"src/game/room/logic/wings/SpineWings.js", "src/game/room/logic/wings/SpineWingsDetail.js"]);
for (const f of fails) console.log("LOAD FAIL", f);

/** evaluate an expression in the sandbox (unknown globals become stubs) */
function evalExpr(expr) {
	let err;
	for (let tries = 0; tries < 50; tries++) {
		try { return vm.runInContext(expr, sb.ctx, { timeout: 2000 }); }
		catch (e) { err = e; const m = /^(\w+) is not defined/.exec(e.message); if (!m) break; sb.ctx[m[1]] = sb.STUB; }
	}
	throw err;
}

const items = JSON.parse(fs.readFileSync(path.join(SRC, "res/config/common/items_config.json"), "utf8")).items
	.filter((it) => it.category === "WING");
const out = {};
const errs = [];
for (const it of items) {
	const id = it.id;
	try {
		const w = evalExpr(`Wings.create(${id})`);
		if (!w || !w.__s) { errs.push(`${id}: not a node`); continue; }
		const entry = { name: it.name, wings: sb.tree(w), show: null };
		// Wings.setSuperModeId(1 / 2): the spine skins that change, by child-index path in the wings tree
		const skins = (node) => { const res = []; (function walk(n, p) { if (!n || !n.__s) return;
			if (n.__kind === "spine" && n.__s.skin) res.push({ path: p, skin: n.__s.skin });
			n.__children.forEach((c, i) => walk(c, p.concat([i]))); })(node, []); return res; };
		const bySm = {};
		for (const sm of [0, 1, 2]) {
			try {
				const ws = evalExpr(`(function(){ var w = Wings.create(${id}); w.setSuperModeId(${sm}); return w; })()`);
				bySm[sm] = skins(ws);
			} catch (e) { bySm[sm] = []; }
		}
		if (JSON.stringify(bySm[0]) !== JSON.stringify(bySm[1]) || JSON.stringify(bySm[0]) !== JSON.stringify(bySm[2]))
			entry.superModeSkins = bySm;
		try {
			const s = evalExpr(`WingEffectShow.create(${id})`);
			if (s && s.__s && s.__children.length) entry.show = sb.tree(s);
		} catch (e) { /* no show animation for this wing */ }
		out[id] = entry;
	} catch (e) { errs.push(`${id}: ${e.message.split("\n")[0]}`); }
}
const dst = path.join(ROOT, "assets/common/config/wing_layout.json");
fs.writeFileSync(dst, JSON.stringify(out, null, "\t") + "\n");
console.log(`wings=${Object.keys(out).length}/${items.length} -> ${path.relative(ROOT, dst)}`);
for (const e of errs) console.log("FAIL", e);
