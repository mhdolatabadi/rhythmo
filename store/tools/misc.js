const { chromium } = require('playwright');
const source = process.env.RHYTHMO_ASSET_ORIGIN
  ? new URL('/store/tools/', process.env.RHYTHMO_ASSET_ORIGIN).href
  : 'file://' + __dirname + '/';
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROME_PATH || undefined, args: ['--no-sandbox'] });
  for (const [page, width, height, out] of [
    ['feature.html', 1024, 500, '/../listing/feature-graphic-1024x500.png'],
    ['social.html', 1200, 630, '/../../server/internal/httpapi/public/social.png'],
  ]) {
    const p = await b.newPage({ viewport: { width, height } });
    await p.goto(new URL(page, source).href); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(300);
    await p.screenshot({ path: __dirname + out });
    await p.close();
  }
  await b.close();
})();
