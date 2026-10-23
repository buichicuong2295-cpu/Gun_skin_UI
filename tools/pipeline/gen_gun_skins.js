// assets/common/config/gun_skin_config.json — every gun skin of src/game/gun-skin (ConfigGunSkin from
// GUN_SKIN_CONFIGS): the spine node it builds (atlas, skin, scale, rotation, position, mixes, aura children) for each
// chair x super mode and for the shop preview (setUpForShop, per super mode), plus its animation rules (idle / shoot names, rotating shoot anims, time scale, width).
// Captured by running the classes in cc_sandbox. GunSkin.gd rebuilds a skin from it.
// Usage: node tools/pipeline/gen_gun_skins.js [client_master_dir] [market]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const sb = require("./cc_sandbox")(SRC, MARKET);

sb.loadRes();
const G = "src/game/gun-skin/";
const fails = sb.load(["src/game/room/RoomConstants.js", "src/game/item/ItemConstants.js", G + "BaseGunSkin.js", G + "SpineGunSkin.js",
	G + "GunSkinConfigsSimple.js", G + "GunSkinConfigsAtkAnim.js", G + "GunSkinConfigsSuperMode.js", G + "GunSkinConfigsSecretSkins.js",
	G + "GunSkinRegistry.js"]);
for (const f of fails) console.log("LOAD FAIL", f);
sb.ctx.ItemsManager = { getInstance: () => ({ getItemsBuffWithAttributeType: () => 0 }) };
sb.ctx.PegasusSkillInfo = { getSkillInfo: () => null };
sb.ctx.game = { userData: { isMe: () => false } };

const evalExpr = (e) => vm.runInContext(e, sb.ctx, { timeout: 2000 });
const cfgs = evalExpr("GUN_SKIN_CONFIGS");
const out = {};
const errs = [];
const spriteState = (g) => sb.tree(g._spriteObject);
for (const id of Object.keys(cfgs)) {
	try {
		const cfg = cfgs[id];
		const g = evalExpr(`new ConfigGunSkin(${id})`);
		const entry = {
			timeScale: g.getTimeScale(), width: g.getWidth(),
			idle: g.getIdleAnimationName(), shoot: g.getShootAnimationName(), shootSuper: g.getShootSuperAnimationName(),
			rotatingShootAnims: cfg.rotatingShootAnims || null, rotateShootAnimsInAllModes: !!cfg.rotateShootAnimsInAllModes,
			useShootSuperInSuperMode: !!cfg.useShootSuperInSuperMode,
			shootByModeId: cfg.shootByModeId || null,
			// stickers sent as chat emo (GunSkinRegistry._applyStickerConfig): {value} | {byMode:{normal,super}} | {bySuperModeId}
			onCaughtBoss: cfg.onCaughtBoss ? JSON.parse(JSON.stringify(cfg.onCaughtBoss)) : null,
			onBankrupt: cfg.onBankrupt ? JSON.parse(JSON.stringify(cfg.onBankrupt)) : null,
			byChair: {},
		};
		for (let chair = 0; chair < 4; chair++) {
			entry.byChair[chair] = {};
			for (const sm of [0, 1, 2]) {
				const k = evalExpr(`(function(){ var g = new ConfigGunSkin(${id}); g.setChair(${chair}); g.setSuperModeId(${sm}); return g; })()`);
				entry.byChair[chair][sm] = { sprite: spriteState(k), idle: k.getIdleAnimationName(), shoot: k.getShootAnimationName() };
			}
		}
		// the shop preview (BaseGunSkin.create + [setSuperModeId] + setUpForShop: MedalShopBuyPopup, ItemHint), no chair
		entry.shop = {};
		for (const sm of [0, 1, 2]) {
			const k = evalExpr(`(function(){ var g = new ConfigGunSkin(${id}); if (${sm} > 0) g.setSuperModeId(${sm}); g.setUpForShop(); return g; })()`);
			entry.shop[sm] = { sprite: spriteState(k), idle: k.getIdleAnimationName(), shoot: k.getShootAnimationName() };
		}
		// ItemHint._getGunSkinCycleModes / _scheduleGunSkinSuperModeCycle: the super modes the hint preview cycles
		const sm = cfg.superMode;
		let cycle = [];
		if (sm && sm.reloadAtlas) cycle = sm.previewModes || [];
		else if (sm && sm.skins) {
			const seen = {};
			for (const m of Object.keys(sm.skins).sort((a, b) => Number(a) - Number(b))) {
				if (!seen[sm.skins[m]]) { seen[sm.skins[m]] = true; cycle.push(Number(m)); }
			}
		}
		entry.previewModes = cycle;
		entry.reloadAtlas = !!(sm && sm.reloadAtlas);
		out[id] = entry;
	} catch (e) { errs.push(`${id}: ${e.message.split("\n")[0]}`); }
}
const dst = path.join(ROOT, "assets/common/config/gun_skin_config.json");
fs.writeFileSync(dst, JSON.stringify(out) + "\n");
console.log(`gun skins=${Object.keys(out).length}/${Object.keys(cfgs).length} -> ${path.relative(ROOT, dst)}`);
for (const e of errs) console.log("FAIL", e);
