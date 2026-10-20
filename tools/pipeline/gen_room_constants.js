// scripts/room/room_constants.gd from client_master src/game/room/RoomConstants.js:
//   FishType.X, BuffId.X, GunModeId.X, RoomConstants.ROOM_TYPE / FISH_NOT_ROTATE / FISH_FLIP_X / ELEMENTAL_DRAGONS / COUNTED_BOSSES
// Usage: node tools/pipeline/gen_room_constants.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const js = fs.readFileSync(path.join(SRC, "src/game/room/RoomConstants.js"), "utf8");
const ctx = { cc: { p: (x, y) => ({ x, y }) } };
vm.runInNewContext(js + "\n;this.RoomConstants = RoomConstants; this.FishType = FishType; this.BUFF_ID = BUFF_ID; this.GunModeId = GunModeId;", ctx);

const val = (v) => (Array.isArray(v) ? `[${v.join(", ")}]` : JSON.stringify(v));
const consts = (obj) => Object.entries(obj).filter(([, v]) => typeof v !== "object" || Array.isArray(v)).map(([k, v]) => `const ${k} := ${val(v)}`);

const out = [
	"## GENERATED from client_master src/game/room/RoomConstants.js. Do not edit.",
	"## Regenerate: node tools/pipeline/gen_room_constants.js",
	"class_name RoomConstants",
	"extends RefCounted",
	"",
	"## RoomConstants.ROOM_TYPE",
	`const ROOM_TYPE := ${JSON.stringify(ctx.RoomConstants.ROOM_TYPE)}`,
	...consts(Object.fromEntries(Object.entries(ctx.RoomConstants).filter(([k]) => k !== "ROOM_TYPE"))),
	"",
	"",
	"## FishType",
	"class FishType:",
	...consts(ctx.FishType).map((l) => "\t" + l),
	"",
	"",
	"## BUFF_ID",
	"class BuffId:",
	...consts(ctx.BUFF_ID).map((l) => "\t" + l),
	"",
	"",
	"## GunModeId",
	"class GunModeId:",
	...consts(ctx.GunModeId).map((l) => "\t" + l),
	"",
];
fs.writeFileSync(path.join(ROOT, "scripts/room/room_constants.gd"), out.join("\n"));
console.log(`FishType: ${Object.keys(ctx.FishType).length}, BUFF_ID: ${Object.keys(ctx.BUFF_ID).length}`);
