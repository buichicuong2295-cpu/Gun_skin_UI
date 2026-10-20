// Golden data for test_proto.gd: encode samples with the ORIGINAL protobufjs build (client_master src/protobuf)
// Run: node tests/parity/gen_proto_golden.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
// protobuf.js is UMD -> CommonJS export under node; protobuf_game.js expects a global `protobuf`
const ctx = { console, protobuf: require(path.join(SRC, "src/protobuf/protobuf.js")) };
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(SRC, "src/protobuf/protobuf_game.js"), "utf8"), ctx, { filename: "protobuf_game.js" });
const P = ctx.protobuf.roots.game.ica.proto;

const samples = [
	["ingame.RequestFire", { hordeId: 123456789012, amountHit: 1, bulletId: -5 }],
	["ingame.ResponseFire", {
		userId: 98765, hordeId: 4294967296, amountDead: 2, rewardFish: { reward: 1500, exp: 7, gold: 1500, goldBonus: 0 },
		jackpotReward: 0, lionHordeId: -1,
	}],
	["common.Buff", { type: 3, effect1: -100, effect2: 25, expiredSecond: 1760000000, amount: 1, duration: 60, id: 9, effect2New: [1, -2, 300000] }],
	["profile.ResponseProfileInfo", { userId: 1, userName: "Cá vàng ✓", userLevel: 99, rankingMedal: { 1: 3, 7: -1 }, equipments: [5, 6], permanentSkins: [] }],
	["endless_boss.GeneralInfo", { currentMapID: 2, consts: { speed: 1.5, "hp.max": -3.25 }, isPlayInProgress: true }],
	["endless_boss.MonsterPhaseConfig", { hpPercent: 0.3333333333333333, attackBonus: 1e-9, skillIndices: [0, 1, 2147483647, -2147483648] }],
];

// static build has no toObject: walk fields via our extracted schema, read through prototype defaults (= what game code sees)
const schema = require(path.join(ROOT, "protocol/proto_schema.json"));
const num = (v) => (v && typeof v.toNumber === "function" ? v.toNumber() : v);
const val = (type, v) => (v != null && type.includes(".") ? plain(type, v) : num(v));
function plain(full, m) {
	const o = {};
	for (const [name, type, label] of Object.values(schema[full])) {
		const v = m[name];
		if (label === "repeated") o[name] = v.map((x) => val(type, x));
		else if (label === "map") o[name] = Object.fromEntries(Object.entries(v).map(([k, x]) => [k, val(type, x)]));
		else o[name] = val(type, v);
	}
	return o;
}
const toPlain = (type, m) => plain("ica.proto." + type, m);
const out = samples.map(([type, obj]) => {
	const T = type.split(".").reduce((o, k) => o[k], P);
	const bytes = Array.from(T.encode(T.create(obj)).finish());
	return { type, input: obj, bytes, decoded: toPlain(type, T.decode(Uint8Array.from(bytes))) };
});
fs.writeFileSync(path.join(__dirname, "proto_golden.json"), JSON.stringify(out, null, 1) + "\n");
console.log("wrote", out.length, "samples");
