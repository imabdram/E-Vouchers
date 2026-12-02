// Renders the admin Reports page against real data, for review without a deploy.
//
//   npm run preview:reports
//
// Starts the API on a spare port, builds admin/dist if needed, signs in as an
// admin (optional: SMOKE_USERNAME / SMOKE_PASSWORD), screenshots the Reports
// page and writes it to docs/screens/admin_reports.png.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { chromium } from 'playwright';

const root = process.cwd();
const dist = path.join(root, 'admin', 'dist');
const out = path.join(root, 'docs', 'screens', 'admin_reports.png');
const port = 8790;

if (!fs.existsSync(path.join(dist, 'index.html'))) {
  console.error('admin/dist is missing - run `npm run build` first.');
  process.exit(1);
}
fs.mkdirSync(path.dirname(out), { recursive: true });

const server = spawn(process.execPath, ['server/index.js'], {
  cwd: root,
  env: { ...process.env, PORT: String(port), NODE_ENV: 'production' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
server.stdout.on('data', () => {});
server.stderr.on('data', (chunk) => process.stderr.write(chunk));

const base = `http://127.0.0.1:${port}`;
const username = process.env.SMOKE_USERNAME || '';
const password = process.env.SMOKE_PASSWORD || '';

async function waitForApi() {
  for (let attempt = 0; attempt < 40; attempt += 1) {
    try {
      const response = await fetch(`${base}/api/health`);
      if (response.ok) return;
    } catch {
      // server still starting
    }
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  throw new Error('API did not start');
}

let browser;
try {
  await waitForApi();
  browser = await chromium.launch();
  const context = await browser.newContext({ viewport: { width: 1500, height: 1100 } });
  const page = await context.newPage();

  if (username && password) {
    const response = await page.request.post(`${base}/api/auth/login`, {
      data: { username, password, client: 'web' },
    });
    if (!response.ok()) {
      throw new Error(`Login failed (${response.status()}) for ${username}`);
    }
  }

  await page.goto(`${base}/reports`, { waitUntil: 'networkidle' });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: out, fullPage: true });
  console.log(`Saved ${path.relative(root, out)}`);
  if (!username) {
    console.log('Hint: set SMOKE_USERNAME / SMOKE_PASSWORD to render the signed-in page.');
  }
} finally {
  await browser?.close();
  server.kill();
}
