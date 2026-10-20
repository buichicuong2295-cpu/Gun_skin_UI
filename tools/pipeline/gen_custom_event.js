// scripts/core/custom_event.gd from client_master src/CustomEvent.js (CUSTOM_EVENT names)
// Usage: node tools/pipeline/gen_custom_event.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const js = fs.readFileSync(path.join(SRC, "src/CustomEvent.js"), "utf8");
const ctx = {};
vm.runInNewContext(js + "\n;this.CUSTOM_EVENT = CUSTOM_EVENT;", ctx);
const lines = [
	"## CustomEvent — GENERATED from client_master src/CustomEvent.js (CUSTOM_EVENT). Do not edit.",
	"## Regenerate: node tools/pipeline/gen_custom_event.js",
	"class_name CustomEvent",
	"extends RefCounted",
	"",
	...Object.entries(ctx.CUSTOM_EVENT).map(([k, v]) => `const ${k} := ${JSON.stringify(v)}`),
	"",
];
fs.writeFileSync(path.join(ROOT, "scripts/core/custom_event.gd"), lines.join("\n"));
console.log(`custom events: ${Object.keys(ctx.CUSTOM_EVENT).length}`);
