import fs from 'node:fs';
import assert from 'node:assert/strict';

const base = process.argv[2] || 'http://127.0.0.1:8789';
const health = await (await fetch(base + '/healthz')).json();
assert.equal(health.uiVersion, 1);
assert.equal(health.uiRevision, 'classic-restored');
assert.equal(health.collections, 5);
assert.equal(health.playtestItems, 4, 'The active backend includes the quick shop and playtest resource update');
assert.equal(health.fishTraffic, 'native-paths-v2', 'The active backend includes the separated fish trajectories');
assert.equal(health.roomTransition, 'late-shots-safe', 'The active backend preserves connections when a shot arrives after leaving');
const html = await (await fetch(base + '/')).text();
const prefix = html.match(/<base href="([^"]+)/)[1];
const manifest = await (await fetch(base + '/release.json')).json();
assert.equal(prefix, '/releases/' + manifest.release + '/');
const response = await fetch(base + prefix + 'index.pck', {headers: {Range: 'bytes=0-31', 'Accept-Encoding': 'gzip'}});
assert.equal(response.status, 206);
assert.equal(response.headers.get('content-encoding'), null);
const expected = Buffer.alloc(32);
const fd = fs.openSync(new URL('../public/index.pck', import.meta.url), 'r');
try { fs.readSync(fd, expected); } finally { fs.closeSync(fd); }
assert.deepEqual(Buffer.from(await response.arrayBuffer()), expected);
const js = await fetch(base + prefix + 'index.js', {method: 'HEAD', headers: {'Accept-Encoding': 'gzip'}});
assert.equal(js.headers.get('content-encoding'), 'gzip');
assert.match(js.headers.get('cache-control'), /immutable/);
for (const file of manifest.files) {
  const head = await fetch(base + prefix + file.name, {method: 'HEAD', headers: {'Accept-Encoding': 'identity'}});
  assert.equal(head.status, 200, file.name);
  assert.equal(Number(head.headers.get('content-length')), file.bytes, file.name);
}
console.log(JSON.stringify({url: base, release: manifest.release, health, rangeCorrect: true, gzip: true, files: manifest.files.length}));
