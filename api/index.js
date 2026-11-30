import { createRequire } from 'node:module';
import { app } from '../server/app.js';

const require = createRequire(import.meta.url);
const fs = require('node:fs');
const path = require('node:path');

// The admin console is built to admin/dist by `npm run build`. Vercel runs the
// build before the function is bundled, so the folder exists at request time;
// serve it ourselves so one domain hosts both the console and /api.
const distCandidates = [
  path.join(process.cwd(), 'admin', 'dist'),
  path.resolve(path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '..', 'admin', 'dist'),
];

function distDir() {
  for (const dir of distCandidates) {
    if (fs.existsSync(path.join(dir, 'index.html'))) return dir;
  }
  return distCandidates[0];
}

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.json': 'application/json; charset=utf-8',
  '.woff2': 'font/woff2',
};

export default function handler(req, res) {
  const url = (req.url || '/').split('?')[0];

  // API routes are handled by Express (it ends the response itself).
  if (url.startsWith('/api')) {
    return app(req, res);
  }

  const dist = distDir();

  if (fs.existsSync(dist)) {
    let file = path.join(dist, url === '/' ? 'index.html' : url);
    // Hash routing does not need rewrites, but the React app is served on any
    // path so a deep link still loads the console.
    if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) {
      file = path.join(dist, 'index.html');
    }
    if (fs.existsSync(file)) {
      res.statusCode = 200;
      res.setHeader('Content-Type', types[path.extname(file)] || 'application/octet-stream');
      res.setHeader('Cache-Control', url.startsWith('/assets/')
        ? 'public, max-age=31536000, immutable'
        : 'no-cache');
      fs.createReadStream(file).pipe(res);
      return undefined;
    }
  }

  res.statusCode = 404;
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.end('<h1>Admin console not built</h1><p>Run <code>npm run build</code>.</p>');
  return undefined;
}
