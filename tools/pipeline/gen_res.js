// scripts/core/res.gd from client_master src/resource.js (`res` table): one constant per key whose file exists in the
// Godot project, so ported code writes Res.PopInformWithEmo where JS wrote res.PopInformWithEmo.
//   "content/<x>.json" (layout)       -> res://scenes/content/<x>.tscn
//   any other file                    -> res://assets/markets/<mk>/<path> if present, else res://assets/common/<path>
//   spine "<x>.json" with .atlas      -> res://.../<x>.spine-json
// Keys whose file is missing are listed at the end of the file as comments (often web-only or unused assets).
// Usage: node tools/pipeline/gen_res.js [client_master_dir] [market]   (run after build_assets/build_ui)
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const MARKET = process.argv[3] || "vn";
const js = fs.readFileSync(path.join(SRC, "src/resource.js"), "utf8");

// evaluate the `res` object literal only
const start = js.indexOf("var res = {");
let depth = 0, end = -1;
for (let k = js.indexOf("{", start); k < js.length; k++) {
	if (js[k] === "{") depth++;
	else if (js[k] === "}" && --depth === 0) { end = k + 1; break; }
}
const res = vm.runInNewContext("(" + js.slice(js.indexOf("{", start), end) + ")", { cc: { sys: { isNative: true } } });

const exists = (p) => fs.existsSync(path.join(ROOT, p));
function resolve(v) {
	if (typeof v !== "string" || !v) return null;
	const rel = v.replace(/^res\//, "");
	if (rel.startsWith("content/") && rel.endsWith(".json")) {
		const t = "scenes/" + rel.replace(/\.json$/, ".tscn");
		return exists(t) ? t : null;
	}
	for (const base of [`assets/markets/${MARKET}`, "assets/common"]) {
		if (rel.endsWith(".json") && exists(`${base}/${rel.replace(/\.json$/, ".spine-json")}`))
			return `${base}/${rel.replace(/\.json$/, ".spine-json")}`;
		if (exists(`${base}/${rel}`)) return `${base}/${rel}`;
	}
	return null;
}

const ok = [], missing = [];
for (const [k, v] of Object.entries(res)) {
	if (!/^[A-Za-z_]\w*$/.test(k)) continue;
	if (typeof v === "object" && v !== null) continue; // nested groups (e.g. res.spine) handled below
	const r = resolve(v);
	(r ? ok : missing).push([k, v, r]);
}
// nested objects, any depth: res.spine.nemo_fish_atlas -> Res.spine_nemo_fish_atlas,
// res.background.menu.normal_island -> Res.background_menu_normal_island
function flatten(prefix, obj) {
	for (const [k, v] of Object.entries(obj)) {
		if (typeof v === "object" && v !== null && !Array.isArray(v)) flatten(`${prefix}_${k}`, v);
		else {
			const r = resolve(v);
			(r ? ok : missing).push([`${prefix}_${k}`, v, r]);
		}
	}
}
for (const [g, obj] of Object.entries(res)) {
	if (typeof obj !== "object" || obj === null || Array.isArray(obj)) continue;
	flatten(g, obj);
}

// flat keys win over flattened nested ones (res.sheet_prophecy vs res.sheet.prophecy); skip GDScript keywords
const GD_KEYWORDS = new Set(["if", "elif", "else", "for", "while", "match", "break", "continue", "pass", "return",
	"class", "class_name", "extends", "is", "in", "as", "self", "signal", "func", "static", "const", "enum", "var",
	"breakpoint", "preload", "await", "yield", "assert", "void", "PI", "TAU", "INF", "NAN", "and", "or", "not", "super"]);
const seen = new Set();
for (let i = 0; i < ok.length; i++) {
	const k = ok[i][0];
	if (seen.has(k) || GD_KEYWORDS.has(k)) {
		missing.push([k + " (duplicate/keyword, skipped)", ok[i][1]]);
		ok.splice(i--, 1);
	} else seen.add(k);
}

const lines = [
	"## Res — GENERATED from client_master src/resource.js (`res` table). Do not edit.",
	"## JS res.X -> Res.X (res.group.X -> Res.group_X). Layout .json -> scenes/content/*.tscn.",
	`## Regenerate: node tools/pipeline/gen_res.js (market ${MARKET})`,
	"class_name Res",
	"extends RefCounted",
	"",
	...ok.map(([k, , r]) => `const ${k} := "res://${r}"`),
	"",
	`## ${missing.length} keys without a file in the project:`,
	...missing.map(([k, v]) => `# ${k}: ${JSON.stringify(v)}`),
	"",
];
fs.writeFileSync(path.join(ROOT, "scripts/core/res.gd"), lines.join("\n"));
console.log(`res: ${ok.length} resolved, ${missing.length} missing`);
