// scripts/item/item_constants.gd from client_master src/game/item/ItemConstants.js:
//   ItemConstants.CATEGORY / GROUP / ATTRIBUTE_TYPE / FROM_FEATURE / ITEM_ID / BuffGoldIds, ITEM_CONFIG
// Usage: node tools/pipeline/gen_item_constants.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const js = fs.readFileSync(path.join(SRC, "src/game/item/ItemConstants.js"), "utf8");
// Protobuf.common.X: enums come from protocol/ (ProtoEnum); any access returns an empty object here
const anyObj = () => new Proxy({}, { get: (t, k) => (k in t ? t[k] : (t[k] = anyObj())) });
const ctx = { Protobuf: anyObj(), meow: { array: { find: (a, f) => a.find(f) } } };
vm.runInNewContext(js.replace(/^var (\w+)/gm, "this.$1") + "\n;this.ItemConstants = ItemConstants; this.ITEM_CONFIG = ITEM_CONFIG;", ctx);
const IC = ctx.ItemConstants;

const isPlain = (v) => typeof v !== "object" || v === null || Array.isArray(v);
const val = (v) => (Array.isArray(v) ? `[${v.map((x) => JSON.stringify(x)).join(", ")}]` : JSON.stringify(v));
const section = (title, cls, obj) => {
	const lines = ["", "", `## ${title}`, `class ${cls}:`];
	for (const [k, v] of Object.entries(obj)) {
		if (isPlain(v)) lines.push(`\tconst ${k} := ${val(v)}`);
		else lines.push(`\tconst ${k} := ${JSON.stringify(v)}`);
	}
	return lines;
};

const out = [
	"## GENERATED from client_master src/game/item/ItemConstants.js. Do not edit.",
	"## Regenerate: node tools/pipeline/gen_item_constants.js",
	"class_name ItemConstants",
	"extends RefCounted",
	"",
	"## ItemConstants.BuffGoldIds",
	`const BUFF_GOLD_IDS := ${val(IC.BuffGoldIds)}`,
	"## ITEM_CONFIG.ITEMS / ITEM_CONFIG.ANIMATION",
	`const ITEM_CONFIG_ITEMS := ${JSON.stringify(ctx.ITEM_CONFIG.ITEMS)}`,
	`const ITEM_CONFIG_ANIMATION := ${JSON.stringify(ctx.ITEM_CONFIG.ANIMATION)}`,
	...section("ItemConstants.CATEGORY", "CATEGORY", IC.CATEGORY),
	...section("ItemConstants.GROUP", "GROUP", IC.GROUP),
	...section("ItemConstants.ATTRIBUTE_TYPE", "ATTRIBUTE_TYPE", IC.ATTRIBUTE_TYPE),
	...section("ItemConstants.FROM_FEATURE", "FROM_FEATURE", IC.FROM_FEATURE),
	...section("ItemConstants.ITEM_ID", "ITEM_ID", IC.ITEM_ID),
	"",
	"",
	"static func isBuffGold(itemId: int) -> bool:",
	"\treturn BUFF_GOLD_IDS.has(itemId)",
	"",
];
fs.mkdirSync(path.join(ROOT, "scripts/item"), { recursive: true });
fs.writeFileSync(path.join(ROOT, "scripts/item/item_constants.gd"), out.join("\n"));
console.log(`ITEM_ID: ${Object.keys(IC.ITEM_ID).length}, CATEGORY: ${Object.keys(IC.CATEGORY).length}`);
