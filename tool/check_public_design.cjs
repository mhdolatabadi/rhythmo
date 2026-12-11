// Run against HTML exported by TestPublicDesignPreview; no live/private data.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');

(async () => {
  const dir = process.env.RHYTHMO_PUBLIC_PREVIEW_DIR;
  assert.ok(dir, 'RHYTHMO_PUBLIC_PREVIEW_DIR is required');
  const assets = path.resolve(__dirname, '../server/internal/httpapi/public');
  const assetTypes = new Map([
    ['/rhythmo.png', 'image/png'],
    ['/fonts/vazirmatn-regular.woff2', 'font/woff2'],
    ['/fonts/vazirmatn-bold.woff2', 'font/woff2'],
  ]);
  const origin = 'https://rhythmo.test';
  const browser = await chromium.launch({
    executablePath: process.env.CHROME_PATH || undefined,
    headless: true,
  });
  try {
    for (const file of fs.readdirSync(dir).filter((name) => name.endsWith('.html'))) {
      for (const width of [360, 1280]) {
        const page = await browser.newPage({ viewport: { width, height: 900 } });
        const url = `${origin}/${file}`;
        await page.route('**/*', async (route) => {
          const request = new URL(route.request().url());
          if (request.href === url) {
            return route.fulfill({ path: path.join(dir, file), contentType: 'text/html; charset=utf-8' });
          }
          const contentType = assetTypes.get(request.pathname);
          if (request.origin === origin && contentType) {
            return route.fulfill({ path: path.join(assets, request.pathname.slice(1)), contentType });
          }
          // Synthetic previews never load external artwork or media.
          return route.abort();
        });
        await page.goto(url);
        await page.evaluate(() => document.fonts.ready);
        const bounds = await page.evaluate(() => ({
          scroll: document.documentElement.scrollWidth,
          main: document.querySelector('main').getBoundingClientRect().width,
          // Hidden controls, like «پخش همه» before its script runs, take no space.
          targets: [...document.querySelectorAll('.button, .brand, footer a, input, a.grow')]
            .filter((node) => !node.closest('[hidden]'))
            .map((node) => node.getBoundingClientRect().height),
        }));
        assert.ok(bounds.scroll <= width, `${file} overflows at ${width}: ${bounds.scroll}`);
        assert.ok(bounds.main <= 960, `${file} exceeds the content cap`);
        assert.ok(bounds.targets.every((height) => height >= 48), `${file} has a short touch target`);
        if (file === 'song.html') {
          const player = await page.locator('audio.player').boundingBox();
          assert.ok(player && player.y + player.height <= 480,
            `Song playback should be reachable above 480px at ${width}px`);
        }
        await page.keyboard.press('Tab');
        assert.equal(await page.evaluate(() => getComputedStyle(document.activeElement).outlineStyle), 'solid');
        await page.screenshot({ path: path.join(dir, `${file}-${width}.png`), fullPage: true });
        console.log(`${file}: ${width}px, no overflow, content capped, targets and focus pass; ${fs.statSync(path.join(dir, file)).size} HTML bytes`);
        await page.close();
      }
    }
  } finally {
    await browser.close();
  }
})().catch((error) => { console.error(error); process.exitCode = 1; });
