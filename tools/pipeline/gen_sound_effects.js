// scripts/core/sound_effects.gd from client_master src/game/loading/logic/ResourceSound.js (soundEffects + other
// top-level sound tables in that file). Paths stay Cocos-relative ("sound/sound/x.mp3"); Sound resolves them
// market-first like the Cocos search paths.
// Usage: node tools/pipeline/gen_sound_effects.js [client_master_dir]
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.resolve(process.argv[2] || path.join(ROOT, "../client_master"));
const js = fs.readFileSync(path.join(SRC, "src/game/loading/logic/ResourceSound.js"), "utf8");
const names = [...js.matchAll(/^var\s+(\w+)\s*=\s*\{/gm)].map((m) => m[1]);
// skip the native "prefix with resPath" loops: Sound resolves market-first at runtime
const ctx = { cc: { sys: { isNative: false } }, gc: { USE_ENCRIPT: true } };
vm.runInNewContext(js + "\n;" + names.map((n) => `this.${n} = ${n};`).join(""), ctx);

const lines = [
	"## SoundEffects — GENERATED from client_master src/game/loading/logic/ResourceSound.js. Do not edit.",
	"## JS soundEffects.button_click -> SoundEffects.button_click (other tables: SoundEffects.<table>_<key>)",
	"## Regenerate: node tools/pipeline/gen_sound_effects.js",
	"class_name SoundEffects",
	"extends RefCounted",
	"",
];
let n = 0;
for (const t of names) {
	for (const [k, v] of Object.entries(ctx[t] || {})) {
		if (typeof v !== "string") continue;
		lines.push(`const ${t === "soundEffects" ? k : `${t}_${k}`} := ${JSON.stringify(v)}`);
		n++;
	}
}
fs.writeFileSync(path.join(ROOT, "scripts/core/sound_effects.gd"), lines.join("\n") + "\n");
console.log(`sound effects: ${n} (tables: ${names.join(", ")})`);
