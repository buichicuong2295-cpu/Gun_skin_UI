import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {createGzip, createGunzip} from 'node:zlib';
import {pipeline} from 'node:stream/promises';

const serverDir = path.dirname(fileURLToPath(import.meta.url));
const project = path.resolve(serverDir, '../..');
const build = fs.realpathSync(path.resolve(project, process.argv[2] || 'build/web/full'));
assert.ok(build.startsWith(path.join(project, 'build', 'web') + path.sep), 'Use an exported build inside this checkout');
const source = execFileSync('git', ['rev-parse', '--short=12', 'HEAD'], {cwd: project, encoding: 'utf8'}).trim();
const stamp = new Date().toISOString().replace(/[^0-9]/g, '').slice(0, 14);
const release = `classic-restored-${source}-${stamp}`;
const config = JSON.parse(fs.readFileSync(path.join(project, 'config_env.json'), 'utf8'));
assert.equal(config.PrototypeServer, 'auto', 'Web build must use its own origin');
assert.equal(config.ServerConnect, 'local', 'Do not ship an ICA dev/live configuration');
const proof = fs.readFileSync(path.join(project, 'qa_logs/ui-v2-flow.log'), 'utf8');
const match = [...proof.matchAll(/\[SkinQA_RESULT\] (\{[^\r\n]+\})/g)].at(-1);
assert.ok(match, 'Run the headless feature verification before packaging');
const result = JSON.parse(match[1]);
assert.deepEqual(result.failures, []);
assert.equal(result.screen_capture, false);
assert.equal(result.ui, 'classic', 'Verify the original UI, not the rejected replacement');
assert.ok(result.checks >= 50);
const catalog = fs.readFileSync(path.join(project, 'protocol/skin_test_catalog.json'));
assert.equal(JSON.parse(catalog).collections.length, 5);
fs.writeFileSync(path.join(serverDir, 'protocol/skin_test_catalog.json'), catalog);

let html = fs.readFileSync(path.join(build, 'index.html'), 'utf8');
const godot = JSON.parse(html.match(/const GODOT_CONFIG = (\{[^\r\n]+\});/)[1]);
for (const [name, bytes] of Object.entries(godot.fileSizes)) {
  assert.equal(fs.statSync(path.join(build, name)).size, bytes, `Incorrect exported size: ${name}`);
}
for (const name of [...godot.gdextensionLibs, 'index.js']) {
  assert.ok(fs.statSync(path.join(build, name)).size > 0, `Missing runtime: ${name}`);
}
assert.ok(!html.includes('<base '), 'Package the untouched Godot export');
html = html.replace('<head>', `<head>\n\t\t<base href="/releases/${release}/">`);

const staged = path.join(serverDir, `public-staged-${stamp}`);
assert.ok(!fs.existsSync(staged));
fs.mkdirSync(staged);
const files = [];
for (const entry of fs.readdirSync(build, {withFileTypes: true})) {
  if (!entry.isFile() || entry.name.endsWith('.gz') || entry.name.endsWith('.tmp')) continue;
  const destination = path.join(staged, entry.name);
  if (entry.name === 'index.html') fs.writeFileSync(destination, html);
  else fs.copyFileSync(path.join(build, entry.name), destination);
  const hash = createHash('sha256');
  for await (const chunk of fs.createReadStream(destination)) hash.update(chunk);
  if (/\.(?:js|wasm|pck)$/.test(entry.name)) {
    await pipeline(fs.createReadStream(destination), createGzip({level: 6}), fs.createWriteStream(destination + '.gz'));
    const restored = createHash('sha256');
    await pipeline(fs.createReadStream(destination + '.gz'), createGunzip(), restored);
    assert.equal(restored.digest('hex'), hash.copy().digest('hex'), `Compressed file mismatch: ${entry.name}`);
  }
  files.push({name: entry.name, bytes: fs.statSync(destination).size, sha256: hash.digest('hex'), gzipBytes: fs.existsSync(destination + '.gz') ? fs.statSync(destination + '.gz').size : null});
}
const manifest = {release, source, createdAt: new Date().toISOString(), ui: 'classic', collections: 5, checks: result.checks, files};
fs.writeFileSync(path.join(staged, 'release.json'), JSON.stringify(manifest, null, 2) + '\n');
const live = path.join(serverDir, 'public');
const backup = path.join(project, 'qa_logs', `web-backup-${stamp}`);
if (fs.existsSync(live)) fs.renameSync(live, backup);
try { fs.renameSync(staged, live); }
catch (error) { if (fs.existsSync(backup)) fs.renameSync(backup, live); throw error; }
console.log(JSON.stringify({release, source, public: live, backup, rawBytes: files.reduce((sum, f) => sum + f.bytes, 0), transferBytes: files.reduce((sum, f) => sum + (f.gzipBytes ?? f.bytes), 0)}, null, 2));
