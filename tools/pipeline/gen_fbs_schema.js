// FlatBuffers schema for the Godot client, parsed from client_master/tools/protocol/flatbuffers/schema/*.fbs
// at the commit client_master pins for the submodule (read with `git archive`).
// The ICA schemas only use: namespace, include, table, enum (no struct/union), so a small parser is enough;
// anything else makes the script fail loudly.
//
// Outputs:
//   protocol/fbs_schema.json      {"tables": {"ica.protocol.guild.GuildJoinRequest": [[name, type, isVector, default], ...]},
//                                  "enums": {"ica.protocol.common.ErrorCode": {"type": "byte", "values": {"Success": 1, ...}}}}
//                                  field index in the array = vtable slot; type = scalar | "string" | full table name
//                                  (enum fields are stored as their underlying scalar)
//   scripts/network/fbs_enum.gd   FbsEnum.<namespace_path>.<Enum>.<VALUE>
// Usage: node tools/pipeline/gen_fbs_schema.js [client_master_dir] [--ref <protocol git ref>]
const fs = require("fs");
const path = require("path");
const { pinnedRef, extractProtocol } = require("./protocol_ref");

const ROOT = path.resolve(__dirname, "../..");
const args = process.argv.slice(2);
const refIdx = args.indexOf("--ref");
let REF = refIdx >= 0 ? args.splice(refIdx, 2)[1] : null;
const SRC = path.resolve(args[0] || path.join(ROOT, "../client_master"));
if (!REF) REF = pinnedRef(SRC);

const tmp = extractProtocol(SRC, REF, ["flatbuffers/schema"]);
const dir = path.join(tmp, "flatbuffers/schema");

const SCALARS = new Set(["bool", "byte", "ubyte", "short", "ushort", "int", "uint", "long", "ulong", "float", "double",
	"int8", "uint8", "int16", "uint16", "int32", "uint32", "int64", "uint64", "float32", "float64"]);
const ALIAS = { int8: "byte", uint8: "ubyte", int16: "short", uint16: "ushort", int32: "int", uint32: "uint",
	int64: "long", uint64: "ulong", float32: "float", float64: "double" };

const rawTables = {}; // full name -> {ns, fields: [{name, type, isVector, def, id}]}
const enums = {};
for (const file of fs.readdirSync(dir).filter((f) => f.endsWith(".fbs"))) {
	const text = fs.readFileSync(path.join(dir, file), "utf8").replace(/\/\/.*$/gm, "").replace(/\/\*[\s\S]*?\*\//g, "");
	let ns = "";
	const re = /\s*(namespace\s+([\w.]+)\s*;|include\s+"[^"]*"\s*;|root_type\s+\w+\s*;|attribute\s+"[^"]*"\s*;|(table|struct)\s+(\w+)[^{]*\{([^}]*)\}|enum\s+(\w+)\s*:\s*(\w+)[^{]*\{([^}]*)\}|union\s+\w+|file_identifier[^;]*;|file_extension[^;]*;)/gy;
	let m;
	let pos = 0;
	while ((m = re.exec(text))) {
		pos = re.lastIndex;
		if (m[2]) ns = m[2];
		else if (m[3] === "struct" || /^\s*union/.test(m[1])) throw new Error(`${file}: struct/union not supported: ${m[1].slice(0, 60)}`);
		else if (m[3] === "table") {
			const fields = [];
			for (const decl of m[5].split(";").map((x) => x.trim()).filter(Boolean)) {
				const fm = /^(\w+)\s*:\s*(\[\s*)?([\w.]+)\s*\]?\s*(?:=\s*([^\s(]+))?\s*(?:\((.*)\))?$/.exec(decl);
				if (!fm) throw new Error(`${file}: cannot parse field "${decl}"`);
				const idAttr = fm[5] && /\bid\s*:\s*(\d+)/.exec(fm[5]);
				if (fm[5] && /deprecated/.test(fm[5])) fields.push({ deprecated: true, name: fm[1] });
				else fields.push({ name: fm[1], type: fm[3], isVector: !!fm[2], def: fm[4], id: idAttr ? +idAttr[1] : null });
			}
			rawTables[`${ns}.${m[4]}`] = { ns, fields };
		} else if (m[6]) {
			const values = {};
			let next = 0;
			for (const item of m[8].split(",").map((x) => x.trim()).filter(Boolean)) {
				const im = /^(\w+)\s*(?:=\s*(-?\w+))?$/.exec(item);
				if (!im) throw new Error(`${file}: cannot parse enum item "${item}"`);
				next = im[2] !== undefined ? Number(im[2]) : next;
				values[im[1]] = next++;
			}
			enums[`${ns}.${m[6]}`] = { type: ALIAS[m[7]] || m[7], values };
		}
	}
	if (text.slice(pos).trim()) throw new Error(`${file}: unparsed text near "${text.slice(pos).trim().slice(0, 80)}"`);
}
fs.rmSync(tmp, { recursive: true, force: true });

// resolve a type name the way flatc does: current namespace, then parents, then fully qualified
function resolve(type, ns) {
	if (SCALARS.has(type)) return { kind: "scalar", type: ALIAS[type] || type };
	if (type === "string") return { kind: "string", type };
	const parts = ns.split(".");
	for (let i = parts.length; i >= 0; i--) {
		const full = [...parts.slice(0, i), type].filter(Boolean).join(".");
		if (rawTables[full]) return { kind: "table", type: full };
		if (enums[full]) return { kind: "enum", type: enums[full].type, enumName: full };
	}
	throw new Error(`unknown type ${type} in namespace ${ns}`);
}

const tables = {};
for (const [name, t] of Object.entries(rawTables)) {
	const slots = [];
	t.fields.forEach((f, i) => {
		const slot = f.id ?? i;
		if (f.deprecated) { slots[slot] = null; return; }
		const r = resolve(f.type, t.ns);
		let def = null;
		if (r.kind === "scalar" || r.kind === "enum") {
			if (f.def === undefined) def = r.type === "bool" ? false : 0;
			else if (r.kind === "enum" && enums[r.enumName].values[f.def] !== undefined) def = enums[r.enumName].values[f.def];
			else if (r.type === "bool") def = f.def === "true";
			else def = Number(f.def);
		}
		slots[slot] = [f.name, r.type, f.isVector, def];
	});
	tables[name] = slots;
}

fs.mkdirSync(path.join(ROOT, "protocol"), { recursive: true });
fs.writeFileSync(path.join(ROOT, "protocol/fbs_schema.json"), JSON.stringify({ ref: REF, tables, enums }, null, "\t") + "\n");

// FbsEnum.gd — namespaces become nested classes joined with "_" (ica.protocol.common -> common)
const godotClasses = new Set(fs.readFileSync(path.join(__dirname, "godot_classes.txt"), "utf8").split(/\r?\n/));
const byNs = {};
for (const [full, e] of Object.entries(enums)) {
	const parts = full.replace(/^ica\.protocol\.?/, "").split(".");
	const name = parts.pop();
	(byNs[parts.join("_") || "root"] ||= {})[name] = e.values;
}
const lines = [
	`## FbsEnum — GENERATED from client_master tools/protocol @ ${REF.slice(0, 8)} (flatbuffers .fbs enums). Do not edit.`,
	"## Usage: ica.protocol.common.ErrorCode.Success -> FbsEnum.common.ErrorCode.Success",
	"## Regenerate: node tools/pipeline/gen_fbs_schema.js",
	"class_name FbsEnum",
	"extends RefCounted",
];
for (const ns of Object.keys(byNs).sort()) {
	lines.push("", "", `class ${ns}:`);
	for (const [name, values] of Object.entries(byNs[ns])) {
		lines.push(`\tenum ${godotClasses.has(name) ? name + "_" : name} {`);
		for (const [k, v] of Object.entries(values)) lines.push(`\t\t${k} = ${v},`);
		lines.push("\t}");
	}
}
fs.writeFileSync(path.join(ROOT, "scripts/network/fbs_enum.gd"), lines.join("\n") + "\n");
console.log(`flatbuffers @ ${REF.slice(0, 8)}: ${Object.keys(tables).length} tables, ${Object.keys(enums).length} enums`);
