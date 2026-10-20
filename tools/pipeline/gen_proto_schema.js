// Protobuf schema for the Godot client.
// Source of truth: client_master/tools/protocol (.proto) at the commit client_master pins for the submodule
// (read with `git archive`, the working checkout is never touched). The shipped JS bundle
// (src/protobuf/protobuf_game.js) is overlaid on top: it is what the Cocos client runs against the server today
// and is sometimes built from a newer protocol commit than the pin. Same field number with a different
// name/type -> the JS bundle wins and the conflict is reported.
//
// Outputs:
//   protocol/proto_schema.json    {"ica.proto.ingame.RequestFire": {"1": ["hordeId", "int64", "", ""], ...}, ...}
//                                  field = [name (camelCase, like protobufjs), type, label("" | "repeated" | "map"), mapKeyType]
//                                  type = scalar name or full message name (enums are int32)
//   scripts/network/proto_cmd.gd  ProtoCmd constants (Protobuf.command.CmdId = ProtoCommand)
//   scripts/network/proto_enum.gd ProtoEnum.<package>.<Enum>.<VALUE> (Protobuf.<package>.<Enum>.<VALUE>)
// Usage: node tools/pipeline/gen_proto_schema.js [client_master_dir] [--ref <protocol git ref>]
const fs = require("fs");
const path = require("path");
const { pinnedRef, extractProtocol } = require("./protocol_ref");
const pb = require("protobufjs");

const ROOT = path.resolve(__dirname, "../..");
const args = process.argv.slice(2);
const refIdx = args.indexOf("--ref");
let REF = refIdx >= 0 ? args.splice(refIdx, 2)[1] : null;
const SRC = path.resolve(args[0] || path.join(ROOT, "../client_master"));

// ---------------------------------------------------------------- .proto at the pinned commit
if (!REF) REF = pinnedRef(SRC);
const tmp = extractProtocol(SRC, REF, ["protobuf/define"]);
const defineDir = path.join(tmp, "protobuf/define");
const files = fs.readdirSync(defineDir).filter((f) => f.endsWith(".proto")).map((f) => path.join(defineDir, f));
const root = new pb.Root();
root.loadSync(files, { keepCase: false });
root.resolveAll();
fs.rmSync(tmp, { recursive: true, force: true });

const schema = {};
const enums = {}; // package -> {EnumName: {VALUE: n}}
(function walk(ns) {
	for (const o of ns.nestedArray || []) {
		if (o instanceof pb.Type) {
			const f = {};
			for (const fl of o.fieldsArray) {
				const rt = fl.resolvedType;
				const type = rt ? (rt instanceof pb.Enum ? "int32" : rt.fullName.slice(1)) : fl.type;
				f[fl.id] = [fl.name, type, fl.map ? "map" : fl.repeated ? "repeated" : "", fl.map ? fl.keyType : ""];
			}
			schema[o.fullName.slice(1)] = f;
		} else if (o instanceof pb.Enum) {
			const pkg = o.fullName.slice(1).replace(/^ica\.proto\./, "").split(".");
			const name = pkg.pop();
			(enums[pkg.join("_")] ||= {})[name] = o.values;
		}
		walk(o);
	}
})(root);
const protoCount = Object.keys(schema).length;

// ---------------------------------------------------------------- overlay: shipped JS bundle
const js = fs.readFileSync(path.join(SRC, "src/protobuf/protobuf_game.js"), "utf8");
const MSG_RE = /o=new p\.([\w.]+);e\.pos<n;\)\{var r=e\.uint32\(\);switch\(r>>>3\)\{(.*?)default:e\.skipType\(7&r\)\}\}return o/g;
const MAP_RE = /case (\d+):o\.(\w+)===u\.emptyObject&&\(o\.\w+=\{\}\);(.*?)o\.\w+\[a\]=s;break;/g;
const jsSchema = {};
const unparsed = [];
let m;
while ((m = MSG_RE.exec(js))) {
	const name = m[1];
	const fields = {};
	const body = m[2].replace(MAP_RE, (_, no, field, inner) => {
		const k = /a=e\.(\w+)\(\)/.exec(inner);
		const v = /s=e\.(\w+)\(\)/.exec(inner) || /s=p\.([\w.]+)\.decode/.exec(inner);
		if (!k || !v) unparsed.push(`${name}.${field} map`);
		else fields[no] = [field, v[1], "map", k[1]];
		return "";
	});
	for (const c of body.split(/(?=case \d+:)/)) {
		const cm = /^case (\d+):(.*)$/.exec(c);
		if (!cm) continue;
		const [, no, code] = cm;
		const f = /o\.(\w+)/.exec(code);
		const t = /p\.([\w.]+)\.decode/.exec(code) || /e\.(\w+)\(\)/.exec(code.replace(/e\.uint32\(\)\+e\.pos/, ""));
		if (!f || !t) { unparsed.push(`${name} case ${no}: ${code.slice(0, 80)}`); continue; }
		fields[no] = [f[1], t[1], code.includes(".push(") ? "repeated" : "", ""];
	}
	jsSchema[name] = fields;
}
const EMPTY_RE = /o=new p\.([\w.]+);e\.pos<n;\)\{var r=e\.uint32\(\);e\.skipType\(7&r\)\}return o/g;
while ((m = EMPTY_RE.exec(js))) jsSchema[m[1]] ||= {};

const conflicts = [];
let jsOnlyMsgs = 0, jsOnlyFields = 0;
for (const [name, fields] of Object.entries(jsSchema)) {
	if (!schema[name]) { schema[name] = fields; jsOnlyMsgs++; continue; }
	for (const [no, f] of Object.entries(fields)) {
		const p = schema[name][no];
		if (!p) jsOnlyFields++;
		else if (JSON.stringify(p) !== JSON.stringify(f)) conflicts.push(`${name} #${no}: proto=${JSON.stringify(p)} js=${JSON.stringify(f)}`);
		schema[name][no] = f;
	}
}

fs.mkdirSync(path.join(ROOT, "protocol"), { recursive: true });
fs.writeFileSync(path.join(ROOT, "protocol/proto_schema.json"), JSON.stringify(schema, null, "\t") + "\n");

// ---------------------------------------------------------------- ProtoCmd (from the JS bundle: what the client actually sends)
const ci = js.indexOf("o.command=((n={}).CmdId=");
const enumText = js.slice(ci, js.indexOf(",t)", ci));
const cmds = [...enumText.matchAll(/t\[e\[(\d+)\]="(\w+)"\]=\1/g)].map((x) => [x[2], +x[1]]);
const protoCmd = enums.command?.CmdId || {};
const cmdDiff = cmds.filter(([n, v]) => protoCmd[n] !== undefined && protoCmd[n] !== v);
fs.writeFileSync(path.join(ROOT, "scripts/network/proto_cmd.gd"), [
	"## ProtoCmd — GENERATED from client_master src/protobuf/protobuf_game.js (Protobuf.command.CmdId = ProtoCommand). Do not edit.",
	"## Regenerate: node tools/pipeline/gen_proto_schema.js",
	"class_name ProtoCmd",
	"extends RefCounted",
	"",
	...cmds.map(([n, v]) => `const ${n} := ${v}`),
	"",
].join("\n"));

// ---------------------------------------------------------------- ProtoEnum
// An enum named like a Godot class (e.g. Theme) would shadow it: suffix with "_" (ProtoEnum.prophecy.Theme_.X).
// Class list: tools/pipeline/godot_classes.txt (regenerate with dump_godot_classes.gd when upgrading Godot).
const godotClasses = new Set(fs.readFileSync(path.join(__dirname, "godot_classes.txt"), "utf8").split(/\r?\n/));
const gdName = (n) => (godotClasses.has(n) ? n + "_" : n);
const renamed = [];
const lines = [
	`## ProtoEnum — GENERATED from client_master tools/protocol @ ${REF.slice(0, 8)} (.proto enums). Do not edit.`,
	"## Usage mirrors JS: Protobuf.endless_boss.BulletType.X -> ProtoEnum.endless_boss.BulletType.X",
	"## Regenerate: node tools/pipeline/gen_proto_schema.js",
	"class_name ProtoEnum",
	"extends RefCounted",
];
for (const pkg of Object.keys(enums).filter((p) => p !== "command").sort()) {
	lines.push("", "", `class ${pkg}:`);
	for (const [name, values] of Object.entries(enums[pkg])) {
		if (gdName(name) !== name) renamed.push(`${pkg}.${name} -> ${gdName(name)}`);
		lines.push(`\tenum ${gdName(name)} {`);
		for (const [k, v] of Object.entries(values)) lines.push(`\t\t${k} = ${v},`);
		lines.push("\t}");
	}
}
fs.writeFileSync(path.join(ROOT, "scripts/network/proto_enum.gd"), lines.join("\n") + "\n");

console.log(`protocol @ ${REF.slice(0, 8)}: ${protoCount} messages, ${Object.values(enums).reduce((a, e) => a + Object.keys(e).length, 0)} enums`);
console.log(`JS bundle overlay: +${jsOnlyMsgs} messages, +${jsOnlyFields} fields, ${conflicts.length} conflicts; ${cmds.length} cmds (${cmdDiff.length} differ from .proto)`);
for (const r of renamed) console.log("ENUM RENAMED (shadows Godot class)", r);
for (const c of conflicts) console.log("CONFLICT (JS wins)", c);
for (const c of cmdDiff) console.log("CMD DIFF", c, "proto=", protoCmd[c[0]]);
for (const u of unparsed) console.log("UNPARSED", u);
