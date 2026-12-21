// Renders every .svg of a folder to a .png of the given width (Playwright's Chromium).
//   node tools/render_svg.js <svg folder> <png folder> <width>
// Used by tools/make_raid_maps.py.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
(async () => {
    const [src, dst, width] = [process.argv[2], process.argv[3], Number(process.argv[4] || 512)];
    fs.mkdirSync(dst, { recursive: true });
    const browser = await chromium.launch();
    const page = await browser.newPage({ deviceScaleFactor: 1, viewport: { width, height: width } });
    for (const f of fs.readdirSync(src).filter((n) => n.endsWith('.svg'))) {
        const svg = fs.readFileSync(path.join(src, f), 'utf8').replace('<svg ', `<svg width="${width}" `);
        await page.setContent(`<body style="margin:0;background:#000">${svg}</body>`);
        await (await page.$('svg')).screenshot({ path: path.join(dst, f.replace(/\.svg$/, '.png')) });
    }
    await browser.close();
})();
