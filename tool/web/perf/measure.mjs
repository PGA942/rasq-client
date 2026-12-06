// Web 版の重さを数字で取る (D-826)。ヘッドレス Chrome(CDP)で perf_main.dart のビルドを開き、手順どおりに動かして測る。
//
//   node tool/web/perf/measure.mjs <build/web> '<クエリ>' '<手順>' [出力の JSON]
//
// 手順は `;` 区切り: wait:ms / click:x,y / scroll:x,y,秒[,1 回の量] / sample:名前 / shot:ファイル
// sample は、そこまでのフレーム時間(rAF の間隔と Flutter の build / raster)と、メモリ(GC の後の JS ヒープ・
// CanvasKit の wasm ヒープ・Chrome のプロセスごとの phys_footprint)を記録する。
import { spawn, execSync } from 'node:child_process';
import { createServer } from 'node:http';
import { readFile, writeFile, mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, extname } from 'node:path';

const [root, query = '', steps = 'wait:8000;sample:idle', outFile] = process.argv.slice(2);
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const PORT = 9300, DEBUG = 9333;
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf', '.css': 'text/css', '.glb': 'model/gltf-binary' };

const server = createServer(async (req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (p.endsWith('/')) p += 'index.html';
  try {
    const body = await readFile(join(root, p));
    res.writeHead(200, { 'content-type': types[extname(p)] ?? 'application/octet-stream' });
    res.end(body);
  } catch {
    res.writeHead(404).end();
  }
}).listen(PORT, '127.0.0.1');

const profile = await mkdtemp(join(tmpdir(), 'rasq-perf-'));
const chrome = spawn(CHROME, [
  '--headless=new', `--remote-debugging-port=${DEBUG}`, `--user-data-dir=${profile}`, '--window-size=1600,1000',
  '--enable-precise-memory-info', '--no-first-run', '--no-default-browser-check', '--disable-background-timer-throttling',
  '--disable-renderer-backgrounding', '--js-flags=--expose-gc', 'about:blank',
], { stdio: 'ignore' });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let targets;
for (let i = 0; i < 300; i++) {
  try { targets = await (await fetch(`http://127.0.0.1:${DEBUG}/json/list`)).json(); if (targets.some((t) => t.type === 'page')) break; } catch {}
  await sleep(200);
}
const ws = new WebSocket(targets.find((t) => t.type === 'page').webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener('open', r, { once: true }));
let seq = 0;
const pending = new Map();
ws.addEventListener('message', (e) => {
  const m = JSON.parse(e.data);
  if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); }
});
const send = (method, params = {}) => new Promise((resolve, reject) => {
  const id = ++seq;
  pending.set(id, (m) => (m.error ? reject(new Error(`${method}: ${m.error.message}`)) : resolve(m.result)));
  ws.send(JSON.stringify({ id, method, params }));
});
const evaluate = async (expression) => (await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true })).result.value;

await send('Page.enable');
await send('Runtime.enable');
await send('Performance.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1600, height: 1000, deviceScaleFactor: 2, mobile: false });
// rAF の間隔を記録する(画面に出る速さ = 体感のフレーム時間)。
await send('Page.addScriptToEvaluateOnNewDocument', { source: `
  window.__raf = []; let last = 0;
  const tick = (t) => { if (last) window.__raf.push(t - last); last = t; requestAnimationFrame(tick); };
  requestAnimationFrame(tick);` });
await send('Page.navigate', { url: `http://127.0.0.1:${PORT}/?${query}` });
for (let i = 0; i < 150 && !(await evaluate('typeof window.rasqPerf === "function"')); i++) await sleep(200);

const pct = (xs, p) => { if (!xs.length) return 0; const s = [...xs].sort((a, b) => a - b); return s[Math.min(s.length - 1, Math.floor(s.length * p))]; };
// プロセスごとの phys_footprint(macOS の footprint。スワップ / 圧縮された分も含む。RSS は混んだ Mac では当てにならない)。
const rss = () => {
  const out = execSync('ps -axo pid=,command=').toString().split('\n').filter((l) => l.includes(profile));
  const by = {};
  for (const l of out) {
    const pid = l.trim().split(/\s+/)[0];
    const type = /--type=(\S+)/.exec(l)?.[1] ?? 'browser';
    let bytes = 0;
    try { bytes = Number(/phys_footprint: (\d+) B/.exec(execSync(`footprint -f bytes -p ${pid} 2>/dev/null`).toString())?.[1] ?? 0); } catch {}
    by[type] = (by[type] ?? 0) + bytes / 2 ** 20;
  }
  by.total = Object.values(by).reduce((a, b) => a + b, 0);
  return Object.fromEntries(Object.entries(by).map(([k, v]) => [k, Math.round(v)]));
};
const samples = [];
for (const step of steps.split(';').map((s) => s.trim()).filter(Boolean)) {
  const [op, arg = ''] = step.split(':');
  const a = arg.split(',');
  if (op === 'wait') await sleep(Number(arg));
  else if (op === 'click') {
    for (const type of ['mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x: +a[0], y: +a[1], button: 'left', clickCount: 1 });
    await sleep(300);
  } else if (op === 'scroll') {
    const end = Date.now() + Number(a[2]) * 1000;
    while (Date.now() < end) {
      await send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: +a[0], y: +a[1], deltaX: 0, deltaY: Number(a[3] ?? 120) });
      await sleep(16);
    }
  } else if (op === 'shot') {
    const { data } = await send('Page.captureScreenshot', { format: 'png' });
    await writeFile(arg, Buffer.from(data, 'base64'));
  } else if (op === 'sample') {
    const raf = await evaluate('(() => { const r = window.__raf; window.__raf = []; return r; })()');
    const fl = JSON.parse(await evaluate('window.rasqPerf(true)'));
    const live = await evaluate('performance.memory.usedJSHeapSize');
    await send('HeapProfiler.collectGarbage');
    await sleep(500);
    const heap = await evaluate('performance.memory.usedJSHeapSize');
    const ck = await evaluate('(() => { const m = window.flutterCanvasKit; return m && m.HEAPU8 ? m.HEAPU8.length : null; })()');
    samples.push({
      label: arg,
      rafFrames: raf.length,
      rafP50: +pct(raf, 0.5).toFixed(1),
      rafP95: +pct(raf, 0.95).toFixed(1),
      rafOver33: raf.filter((x) => x > 33.4).length,
      rafLongestMs: Math.round(Math.max(0, ...raf)),
      flutterFrames: fl.frames,
      // Web のエンジンは FrameTiming の build / raster を 0 で返すので、体感は rAF の間隔で見る。
      postsServed: fl.postsServed ?? null,
      jsHeapLiveMB: Math.round(live / 2 ** 20),
      jsHeapAfterGcMB: Math.round(heap / 2 ** 20),
      canvasKitHeapMB: ck == null ? null : Math.round(ck / 2 ** 20),
      imageCacheMB: Math.round(fl.imageCacheBytes / 2 ** 20),
      imageCacheCount: fl.imageCacheCount,
      imageCacheLive: fl.imageCacheLive,
      footprintMB: rss(),
    });
    console.log(JSON.stringify(samples.at(-1)));
  }
}
if (outFile) await writeFile(outFile, JSON.stringify({ query, steps, samples }, null, 2));
ws.close();
chrome.kill();
server.close();
await sleep(500);
await rm(profile, { recursive: true, force: true });
process.exit(0);
