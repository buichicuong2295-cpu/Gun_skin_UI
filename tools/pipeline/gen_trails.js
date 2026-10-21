// assets/common/config/trail_config.json — VIP bullet trails (src/game/room/logic/bullet/BulletTrail.js +
// TrailConstants.js): for every frame-by-frame trail item, super mode 0..2 and bullet type 0..12, the frames and the
// sprite anchor / scale BulletTrail ends with (init + setBulletType/adjust) and the speed-up clone anchor
// (setAsCloneTrail), captured in cc_sandbox.
// Usage: node tools/pipeline/gen_trails.js [client_master_dir] [market]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const sb = require("./cc_sandbox")(SRC, MARKET);

sb.loadRes();
const fails = sb.load(["src/game/room/RoomConstants.js", "src/game/item/ItemConstants.js", "src/asset/sprite/SpriteFrame.js",
	"src/game/room/logic/bullet/TrailConstants.js", "src/game/room/logic/bullet/BulletTrail.js"]);
for (const f of fails) console.log("LOAD FAIL", f);
// sprite frames by name only (the sandbox has no frame objects)
sb.ctx.SPRITE_FRAME.getSpriteFrames = (names) => (names || []).map((n) => ({ __frame: n }));
sb.ctx.RoomScene = { instance: null };

const evalExpr = (e) => vm.runInContext(e, sb.ctx, { timeout: 2000 });
const ids = evalExpr("BulletTrail.FRAME_BY_FRAME_TRAILS");
const out = {};
const errs = [];
for (const id of ids) {
	const entry = {};
	for (const sm of [0, 1, 2]) {
		try {
			const t = evalExpr(`new BulletTrail(${id}, ${sm})`);
			const frames = (t.listFrames || []).map((f) => f && f.__frame).filter(Boolean);
			const byBullet = [];
			for (let bt = 0; bt <= 12; bt++) {
				t.setBulletType(bt);
				const s = t.sprite.__s;
				const b = { anchorX: s.anchorX, anchorY: s.anchorY, scaleX: s.scaleX, scaleY: s.scaleY, z: t.__s.z };
				// Bullet.xBullet: the speed-up clone shifts the trail anchor (setAsCloneTrail)
				// (on a fresh trail: setAsCloneTrail leaves its anchor for the next setBulletType)
				const tc = evalExpr(`new BulletTrail(${id}, ${sm})`);
				if (typeof tc.setAsCloneTrail === "function") {
					tc.setBulletType(bt);
					tc.setAsCloneTrail();
					if (tc.sprite.__s.anchorX !== b.anchorX || tc.sprite.__s.anchorY !== b.anchorY) {
						b.cloneAnchorX = tc.sprite.__s.anchorX;
						b.cloneAnchorY = tc.sprite.__s.anchorY;
					}
				}
				byBullet.push(b);
			}
			entry[sm] = { frames, byBullet };
		} catch (e) { errs.push(`${id}/${sm}: ${e.message.split("\n")[0]}`); }
	}
	out[id] = entry;
}
const dst = path.join(ROOT, "assets/common/config/trail_config.json");
fs.writeFileSync(dst, JSON.stringify(out) + "\n");
console.log(`trails=${Object.keys(out).length} -> ${path.relative(ROOT, dst)}`);
for (const e of errs) console.log("FAIL", e);
