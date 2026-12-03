const { chromium } = require('playwright');
const source = process.env.RHYTHMO_ASSET_ORIGIN
  ? new URL('/store/tools/', process.env.RHYTHMO_ASSET_ORIGIN).href
  : 'file://' + __dirname + '/';
const fs = require('fs');
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROME_PATH || undefined, args: ['--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 1920, height: 1080 } });
  await p.goto(new URL('teaser.html', source).href);
  await p.evaluate(() => document.fonts.ready);
  await p.waitForFunction(() => [...document.images].every(i => i.complete));
  const dur = await p.evaluate(() => window.DURATION);
  const fps = 30, n = Math.round(dur * fps);
  fs.mkdirSync(__dirname + '/frames', { recursive: true });
  const only = process.argv[2] ? process.argv[2].split(',').map(Number) : null;
  for (let i = 0; i < n; i++) {
    if (only && !only.includes(i)) continue;
    await p.evaluate(t => window.render(t), i / fps);
    await p.screenshot({ path: `${__dirname}/frames/f${String(i).padStart(4, '0')}.jpg`, type: 'jpeg', quality: 95 });
  }
  console.log('frames', n, 'duration', dur);
  await b.close();
})();
