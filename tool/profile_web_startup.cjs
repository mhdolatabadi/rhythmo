// Profile a locally served release build. Use a disposable browser context per run.
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const target = new URL(process.argv[2] || 'http://127.0.0.1:37375/app/');
assert.ok(['localhost', '127.0.0.1'].includes(target.hostname), 'Use a local release build.');
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROME_PATH || undefined });
  console.log('Chromium', b.version());
  try {
    for (const width of [360, 1440]) {
      for (let run = 1; run <= 3; run++) {
        const page = await b.newPage({ viewport: { width, height: 900 } });
        await page.route('https://music.example.com/**', route =>
          route.fulfill({ json: { status: 'ok', playlists: [], items: [] } }));
        await page.addInitScript(() => {
          window.__longTasks = [];
          new PerformanceObserver(e => window.__longTasks.push(...e.getEntries().map(x => x.duration)))
            .observe({ type: 'longtask', buffered: true });
          window.addEventListener('flutter-first-frame', () => { window.__firstFrame = performance.now(); }, { once: true });
        });
        await page.goto(target.href);
        await page.waitForFunction(() => window.__firstFrame > 0, null, { timeout: 20000 });
        console.log(JSON.stringify(await page.evaluate(({ width, run }) => ({
          width, run, firstFrameMs: Math.round(window.__firstFrame),
          longTasks: window.__longTasks.length,
          largestLongTaskMs: Math.max(0, ...window.__longTasks),
          resourcesBytes: performance.getEntriesByType('resource').filter(
            e => e.startTime < window.__firstFrame && e.name.startsWith(location.origin)
          ).reduce((sum, e) => sum + e.encodedBodySize, 0)
        }), {width, run})));
        await page.close();
      }
    }
  } finally { await b.close(); }
})().catch(err => { console.error(err); process.exitCode = 1; });
