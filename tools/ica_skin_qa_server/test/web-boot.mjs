import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawn} from 'node:child_process';
import {setTimeout as delay} from 'node:timers/promises';
import assert from 'node:assert/strict';
import {WebSocket} from 'ws';

const project = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..');
const startUrl = process.argv[2] || 'http://127.0.0.1:8789';
const base = new URL(startUrl).origin;
const guidePreview = new URL(startUrl).searchParams.get('skin-guide') === '1';
const sealPreview = new URL(startUrl).searchParams.get('skin-seal') === '1';
const expectedScreen = process.argv[3] || 'LobbyLayer';
assert.equal(new URL(base).hostname, '127.0.0.1', 'This test only inspects its own localhost build');
const profile = fs.mkdtempSync(path.join(project, 'qa_logs/web-boot-'));
const browser = spawn('C:/Program Files/Google/Chrome/Application/chrome.exe', [
  '--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
  '--no-first-run', '--no-default-browser-check', '--disable-background-networking',
  '--disable-sync', '--disable-component-update', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', 'about:blank',
], {windowsHide: true, stdio: 'ignore'});
let ws;
let sequence = 0;
let session;
const pending = new Map();
const logs = [];
const errors = [];
const failed = [];
const hosts = new Set();
let socketFrames = 0;
function send(method, params = {}, sessionId = session) {
  const id = ++sequence;
  return new Promise((resolve, reject) => {
    pending.set(id, {resolve, reject});
    ws.send(JSON.stringify({id, method, params, ...(sessionId ? {sessionId} : {})}));
  });
}
try {
  const active = path.join(profile, 'DevToolsActivePort');
  for (let i = 0; i < 100 && !fs.existsSync(active); i++) await delay(100);
  assert.ok(fs.existsSync(active), 'Isolated headless browser started');
  const [port, endpoint] = fs.readFileSync(active, 'utf8').trim().split(/\r?\n/);
  ws = new WebSocket(`ws://127.0.0.1:${port}${endpoint}`);
  await new Promise((resolve, reject) => { ws.once('open', resolve); ws.once('error', reject); });
  ws.on('message', data => {
    const event = JSON.parse(data);
    if (event.id) {
      const job = pending.get(event.id);
      if (job) { pending.delete(event.id); event.error ? job.reject(Error(event.error.message)) : job.resolve(event.result); }
      return;
    }
    if (event.method === 'Runtime.consoleAPICalled') {
      const text = event.params.args.map(arg => arg.value ?? arg.description ?? '').join(' ');
      logs.push(text);
      if (event.params.type === 'error') errors.push(text);
    }
    if (event.method === 'Runtime.exceptionThrown') errors.push(event.params.exceptionDetails.exception?.description || event.params.exceptionDetails.text);
    if (event.method === 'Network.loadingFailed') failed.push(event.params.errorText);
    if (event.method === 'Network.requestWillBeSent') {
      const url = event.params.request.url;
      if (/^https?:/.test(url)) hosts.add(new URL(url).host);
    }
    if (event.method === 'Network.webSocketFrameReceived') socketFrames++;
  });
  const {targetId} = await send('Target.createTarget', {url: 'about:blank'}, null);
  session = (await send('Target.attachToTarget', {targetId, flatten: true}, null)).sessionId;
  await send('Runtime.enable');
  await send('Network.enable');
  await send('Page.enable');
  await send('Emulation.setDeviceMetricsOverride', {width: 390, height: 844, deviceScaleFactor: 1, mobile: true});
  await send('Page.navigate', {url: startUrl});
  let ready = false;
  for (let i = 0; i < 180; i++) {
    await delay(500);
    const state = await send('Runtime.evaluate', {expression: 'Boolean(!document.querySelector("#status") && document.querySelector("canvas")?.width > 0)', returnByValue: true});
    const guideReady = !guidePreview || logs.some(line => line.includes('[SkinTouchGuide] collection'));
    const sealReady = !sealPreview || logs.some(line => line.includes('[SkinSealBoard] ready: 9 nodes'));
    if (state.result.value && socketFrames > 10 && guideReady && sealReady && logs.some(line => line.includes('[FrameLog] ' + expectedScreen))) { ready = true; break; }
    if (errors.some(error => /SCRIPT ERROR|Parse Error|Failed loading resource|Resource file not found|abort\(/.test(error))) break;
  }
  await delay(1500);
  const health = await (await fetch(base + '/healthz')).json();
  const result = {ready, expectedScreen, guidePreview, sealPreview, socketFrames, sessions: health.sessions, hosts: [...hosts], failed, errors, screen_capture: false};
  fs.writeFileSync(path.join(project, 'qa_logs/restored-web-boot.json'), JSON.stringify(result, null, 2));
  fs.writeFileSync(path.join(project, 'qa_logs/restored-web-console.log'), logs.join('\n'));
  console.log(JSON.stringify(result));
  assert.equal(ready, true, 'Exported game starts, creates a guest and receives game packets');
  assert.ok(health.sessions >= 1);
  assert.deepEqual(errors, []);
  assert.deepEqual(failed, []);
  assert.deepEqual([...hosts], [new URL(base).host]);
} finally {
  if (ws?.readyState === WebSocket.OPEN) {
    await send('Browser.close', {}, null).catch(() => {});
    ws.close();
  }
  browser.kill();
}
