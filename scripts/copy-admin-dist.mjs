// Vercel publishes ./public as the static site and runs ./api as the function.
//
// The admin console is built by Vite into admin/dist. A Vercel deployment may
// contain several projects in one repo (this repo also has the old scanner's
// static site in ./public), so instead of replacing public/ this copies the
// console into public/console/ and leaves the existing files alone.
//
// The API sends "/" and any deep link to public/console/index.html.
import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const from = path.join(root, 'admin', 'dist');
const to = path.join(root, 'public', 'console');

if (!fs.existsSync(path.join(from, 'index.html'))) {
  console.error('[copy-admin-dist] admin/dist/index.html not found - run npm run build first.');
  process.exit(1);
}

fs.rmSync(to, { recursive: true, force: true });
fs.mkdirSync(path.dirname(to), { recursive: true });
fs.cpSync(from, to, { recursive: true });
console.log('[copy-admin-dist] admin/dist -> public/console');
