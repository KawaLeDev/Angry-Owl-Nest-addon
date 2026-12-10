// Renders docs/design/install-guide.html to install-guide.png (1080 px wide at 2x = 2160 px).
// Run from the repo root: node docs/design/render-install-guide.js
const path = require('path');
const { chromium } = require('playwright');
(async () => {
  const dir = __dirname;
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 800 }, deviceScaleFactor: Number(process.env.SCALE || 2) });
  await page.goto('file://' + path.join(dir, 'install-guide.html'));
  await page.evaluate(() => document.fonts.ready);
  await page.locator('#card').screenshot({ path: path.resolve(dir, process.env.OUT || 'install-guide.png') });
  await browser.close();
})();
