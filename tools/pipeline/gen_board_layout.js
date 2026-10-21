// assets/common/config/board_layout.json — the node tree every reward board class (src/game/board/**, game.XxxBoard)
// builds in its constructor (board / title / glow / avatar / name / reward / effects with their positions), captured
// by running the classes in cc_sandbox. ShareBoard.gd rebuilds a board from it.
// Usage: node tools/pipeline/gen_board_layout.js [client_master_dir] [market]
const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const sb = require("./cc_sandbox")(SRC, MARKET);

sb.loadRes();
sb.ctx.game = {};
const files = ["src/game/room/RoomConstants.js", "src/game/item/ItemConstants.js", "src/game/ui/TextWithIcon.js",
	...sb.listFiles("src/game/board").sort((a, b) => (a.endsWith("ShareBoard.js") ? -1 : b.endsWith("ShareBoard.js") ? 1 : a.localeCompare(b)))];
const loadFails = sb.load(files);
for (const f of loadFails) console.log("LOAD FAIL", f);

const out = {};
const fails = [];
// EffectUtils.catchFish calls setFishSkinId(fish skin) on the mermaid board: the default-skin layout as MermaidBoard,
// the skins with their own board picture (FISH_15_TIENCAVANG_SKIN_4 .. 6) as "MermaidBoard@<skin item id>"
const ID = sb.ctx.ItemConstants.ITEM_ID;
const jobs = [];
for (const name of Object.keys(sb.ctx.game).filter((k) => /Board(_\d+)?$/.test(k)).sort()) {
	jobs.push([name, name, -1]);
	if (name === "MermaidBoard")
		for (const k of ["FISH_15_TIENCAVANG_SKIN_4", "FISH_15_TIENCAVANG_SKIN_5", "FISH_15_TIENCAVANG_SKIN_6"])
			if (ID[k] !== undefined) jobs.push([`${name}@${ID[k]}`, name, ID[k]]);
}
for (const [key, name, skin] of jobs) {
	const C = sb.ctx.game[name];
	if (typeof C !== "function" || C === sb.STUB || name === "ShareBoard") continue;
	try {
		const b = sb.construct(`game.${name}`);
		if (name === "MermaidBoard" && typeof b.setFishSkinId === "function")
			b.setFishSkinId(skin >= 0 ? skin : ID.FISH_15_TIENCAVANG_SKIN_0);
		if (!b || !b.__s) { fails.push(`${key}: not a node`); continue; }
		sb.tagFields(b);
		const call = (m, d) => { try { const v = typeof b[m] === "function" ? b[m]() : d; return typeof v === "number" ? v : d; } catch (e) { return d; } };
		out[key] = {
			tree: sb.tree(b),
			rewardMaxWidth: call("getTextRewardMaxWidth", 150),
			rewardMaxChar: call("getTextRewardMaxCharacter", 17),
			rewardFontSize: call("getTextRewardFontSize", 25),
			numCoins: call("getNumCoins", 20),
		};
	} catch (e) { fails.push(`${name}: ${e.message.split("\n")[0]}`); }
}
const dst = path.join(ROOT, "assets/common/config/board_layout.json");
fs.writeFileSync(dst, JSON.stringify(out, null, "\t") + "\n");
console.log(`boards=${Object.keys(out).length} -> ${path.relative(ROOT, dst)}`);
for (const f of fails) console.log("FAIL", f);
