// Golden data for test_flatbuf.gd: binaries built by the ORIGINAL flatc (client_master/tools/protocol/flatbuffers/flatc.exe)
// from the .fbs at the commit client_master pins.
// Run: node tests/parity/gen_fbs_golden.js [client_master_dir]
//      node tests/parity/gen_fbs_golden.js --verify <user://fbs_ours dir>   (after test_flatbuf.gd)
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { extractProtocol } = require("../../tools/pipeline/protocol_ref");

const ROOT = path.resolve(__dirname, "../..");
const positional = process.argv.slice(2).filter((a, i, all) => a !== "--verify" && all[i - 1] !== "--verify");
const SRC = path.resolve(positional[0] || path.join(ROOT, "../client_master"));
const PROTOCOL = path.join(SRC, "tools/protocol");
const FLATC = path.join(PROTOCOL, "flatbuffers/flatc.exe");
const ref = require(path.join(ROOT, "protocol/fbs_schema.json")).ref;

const tmp = extractProtocol(SRC, ref, ["flatbuffers/schema"]);
const schemaDir = path.join(tmp, "flatbuffers/schema");

// [type, .fbs file, sample (flatc JSON)]
const samples = [
	["guild.GuildJoinRequest", "GuildJoin.fbs", { guildID: 123456, action: -2 }],
	["guild.GuildLeaveRequest", "GuildJoin.fbs", {}],
	["event24.ResponseEvent24Info", "Event24.fbs", {
		quests: [{ id: 1, current: 7, milestones: [] }, { id: 2, current: 0 }],
		milestones: [{ id: 9, require: 100, freeGifts: [{ itemId: 1, amount: 5, amountLong: 9007199254740000 }], passGifts: [] }],
		currentActionPoint: 42, isUnlockedPass: true, priceUnlockPass: 19.99, timeEnd: 1760000000123,
	}],
	["guild.GetListGuildResponse", "GetListGuild.fbs", {
		page: 3, hasMore: true,
		guilds: [{ guildID: 77, guildName: "Hội Cá Vàng ✓", guildDescription: "", requireLevel: 10, score: -5, currentExp: 123456789012 }],
	}],
	["guild.GuildCommonInfoResponse", "GuildCommonInfo.fbs", {
		myGuild: { guildID: 1, guildName: "A", guildLevel: 3 }, isRequestGift: false, hasDailyReward: true,
		numOfHelping: -1, rangeRequireLevel: [1, 50, -7, 2147483647], timeToUpdateChat: 30,
	}],
];

// --verify <dir>: let flatc parse the buffers FlatBuf.encode wrote (test_flatbuf.gd -> user://fbs_ours) and compare
const vIdx = process.argv.indexOf("--verify");
if (vIdx >= 0) {
	const dir = process.argv[vIdx + 1];
	let fail = 0;
	for (const [type, file, sample] of samples) {
		const bin = path.join(dir, `${type}.bin`);
		const full = "ica.protocol." + type;
		fs.copyFileSync(bin, path.join(tmp, "ours.bin"));
		try {
			execFileSync(FLATC, ["-t", "--strict-json", "--raw-binary", "-I", schemaDir, "--root-type", full, "-o", tmp,
				path.join(schemaDir, file), "--", path.join(tmp, "ours.bin")], { stdio: "pipe" });
			const got = JSON.parse(fs.readFileSync(path.join(tmp, "ours.json"), "utf8"));
			const same = (a, b) => JSON.stringify(a, Object.keys(a).sort()) === JSON.stringify(b, Object.keys(b).sort());
			const ok = Object.keys(sample).every((k) => JSON.stringify(got[k]) === JSON.stringify(sample[k]) || (Array.isArray(sample[k]) && sample[k].length === 0 && got[k] === undefined) || same(got[k] || {}, sample[k]));
			console.log(ok ? "PASS" : "FAIL", "flatc reads FlatBuf.encode", type, ok ? "" : JSON.stringify(got));
			if (!ok) fail++;
		} catch (e) {
			fail++;
			console.log("FAIL flatc rejected", type, String(e.stderr || e));
		}
	}
	fs.rmSync(tmp, { recursive: true, force: true });
	console.log("RESULT", fail ? `${fail} FAILED` : "OK");
	process.exit(fail ? 1 : 0);
}

const out = [];
for (const [type, file, sample] of samples) {
	const json = path.join(tmp, "in.json");
	fs.writeFileSync(json, JSON.stringify(sample));
	const full = "ica.protocol." + type;
	execFileSync(FLATC, ["-b", "-I", schemaDir, "--root-type", full, "-o", tmp, path.join(schemaDir, file), json]);
	const bytes = Array.from(fs.readFileSync(path.join(tmp, "in.bin")));
	out.push({ type, file, input: sample, bytes });
}
fs.writeFileSync(path.join(__dirname, "fbs_golden.json"), JSON.stringify({ ref, samples: out }, null, 1) + "\n");
fs.rmSync(tmp, { recursive: true, force: true });
console.log("wrote", out.length, "samples");
