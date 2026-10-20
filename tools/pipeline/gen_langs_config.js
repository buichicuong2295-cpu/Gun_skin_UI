// scripts/core/langs_config.gd from client_master src/config/ServerConfig.js (LanguageType + langs_config)
// Usage: node tools/pipeline/gen_langs_config.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const js = fs.readFileSync(path.join(SRC, "src/config/ServerConfig.js"), "utf8");

// evaluate only the two object literals (the file also touches gc.*)
const pick = (name) => {
	const i = js.indexOf(`var ${name} = {`);
	let depth = 0, j = js.indexOf("{", i);
	for (let k = j; k < js.length; k++) {
		if (js[k] === "{") depth++;
		else if (js[k] === "}" && --depth === 0) return vm.runInNewContext("(" + js.slice(j, k + 1) + ")");
	}
	throw new Error("not found: " + name);
};
const types = pick("LanguageType");
const cfg = pick("langs_config");

const gd = (v) => (typeof v === "string" ? JSON.stringify(v) : String(v));
const lines = [
	"## LangsConfig — GENERATED from client_master src/config/ServerConfig.js (LanguageType, langs_config). Do not edit.",
	"## Regenerate: node tools/pipeline/gen_langs_config.js",
	"class_name LangsConfig",
	"extends RefCounted",
	"",
	"## LanguageType",
	...Object.entries(types).map(([k, v]) => `const ${k} := ${v}`),
	"",
	"## langs_config: language type -> {countryCode, resPath, langFile, currencyCode, currencySymbol, packageName, fanpage, fanpageID}",
	"const CONFIG := {",
	...Object.entries(cfg).map(([k, v]) => `\t${k}: {${Object.entries(v).map(([a, b]) => `"${a}": ${gd(b)}`).join(", ")}},`),
	"}",
	"",
];
fs.writeFileSync(path.join(ROOT, "scripts/core/langs_config.gd"), lines.join("\n"));
console.log(`langs_config: ${Object.keys(cfg).length} languages`);
