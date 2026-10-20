// scripts/fish_lib/fish_constant.gd from client_master src/game/fish-lib/FishConstant.js:
//   FishConstant.FishCellType, FishConstant.FishCellConfig ({fishId: {dx, dy, scale, rotation}}), FishLibTabIndex
// Usage: node tools/pipeline/gen_fish_lib_constants.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const js = fs.readFileSync(path.join(SRC, "src/game/fish-lib/FishConstant.js"), "utf8");
const ctx = {};
vm.runInNewContext(js + "\n;this.FishCellType = FishCellType; this.FishCellConfig = FishCellConfig;" +
	" this.FishLibTabIndex = FishLibTabIndex; this.FishTutorialTotalPages = FishTutorialTotalPages;", ctx);

const config = Object.entries(ctx.FishCellConfig)
	.map(([id, c]) => `\t${Number(id)}: {"dx": ${c.dx}, "dy": ${c.dy}, "scale": ${c.scale}, "rotation": ${c.rotation}},`);
const out = [
	"## FishConstant — GENERATED from client_master src/game/fish-lib/FishConstant.js. Do not edit.",
	"## Regenerate: node tools/pipeline/gen_fish_lib_constants.js",
	"class_name FishConstant",
	"extends RefCounted",
	"",
	`const FishCellType := ${JSON.stringify(ctx.FishCellType)}`,
	`const FishLibTabIndex := ${JSON.stringify(ctx.FishLibTabIndex)}`,
	`const FishTutorialTotalPages := ${ctx.FishTutorialTotalPages}`,
	"",
	"## FishCellConfig[fishId] = {dx, dy, scale, rotation}",
	"const FishCellConfig := {",
	...config,
	"}",
	"",
];
fs.mkdirSync(path.join(ROOT, "scripts/fish_lib"), { recursive: true });
fs.writeFileSync(path.join(ROOT, "scripts/fish_lib/fish_constant.gd"), out.join("\n"));
console.log(`FishCellConfig: ${config.length}`);
