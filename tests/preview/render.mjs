// Pictures of the game without Studio. From the project folder:
//   (cd tests/preview && npm install)
//   mkdir -p build/shots && SNAPSHOT_DIR=build/shots lune run tests/play
//   node tests/preview/render.mjs build/shots [width height]
// Colours, sizes and layout are close to Roblox; lighting, physics and avatars are not.
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const { chromium } = createRequire(import.meta.url)('playwright');
const here = path.dirname(fileURLToPath(import.meta.url));
const [dir, width = 1280, height = 720] = process.argv.slice(2);
const types = { '.js': 'text/javascript', '.html': 'text/html', '.woff2': 'font/woff2' };

const server = http.createServer((request, response) => {
  const file = path.join(here, path.normalize(decodeURIComponent(request.url)));
  if (!fs.existsSync(file)) return response.writeHead(404).end();
  response.writeHead(200, { 'content-type': types[path.extname(file)] || 'text/plain' }).end(fs.readFileSync(file));
}).listen(0, '127.0.0.1');
await new Promise(done => server.once('listening', done));

const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
const jobs = fs.readdirSync(dir).filter(name => name.endsWith('.json'));
async function worker() {
  for (let name; (name = jobs.shift()); ) {
    const page = await browser.newPage({ viewport: { width: +width, height: +height } });
    page.on('pageerror', error => console.log('page error:', error.message));
    await page.goto(`http://127.0.0.1:${server.address().port}/page.html`);
    await page.waitForFunction('window.ready');
    const spills = await page.evaluate(([d, w, h]) => window.draw(d, w, h), [JSON.parse(fs.readFileSync(path.join(dir, name))), +width, +height]);
    await page.screenshot({ path: path.join(dir, name.replace('.json', '.png')) });
    if (spills.length) console.log(`${name}: text doesn't fit:`, spills);
    await page.close();
  }
}
await Promise.all([worker(), worker(), worker()]);
await browser.close();
server.close();
