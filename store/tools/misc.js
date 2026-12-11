const { chromium } = require('playwright');
const source = process.env.RHYTHMO_ASSET_ORIGIN
  ? new URL('/store/tools/', process.env.RHYTHMO_ASSET_ORIGIN).href
  : 'file://' + __dirname + '/';
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROME_PATH || undefined, args: ['--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 1024, height: 500 } });
  await p.goto(new URL('feature.html', source).href); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(300);
  await p.screenshot({ path: __dirname + '/../listing/feature-graphic-1024x500.png' });
  await b.close();
})();
