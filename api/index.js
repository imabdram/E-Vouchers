import { createRequire } from 'node:module';
import { app } from '../server/app.js';

const require = createRequire(import.meta.url);
const fs = require('node:fs');
const path = require('node:path');

// Every request reaches this function (see the rewrite in vercel.json):
//   /api/*  -> the Express API
//   anything else -> the admin console from public/console, copied there by
//   scripts/copy-admin-dist.mjs during the build.
const consoleCandidates = [
  path.join(process.cwd(), 'public', 'console'),
  path.join(process.cwd(), 'admin', 'dist'),
];

function consoleDir() {
  for (const dir of consoleCandidates) {
    if (fs.existsSync(path.join(dir, 'index.html'))) return dir;
  }
  return consoleCandidates[0];
}

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.json': 'application/json; charset=utf-8',
  '.webmanifest': 'application/manifest+json',
  '.woff2': 'font/woff2',
};

export default function handler(req, res) {
  const url = (req.url || '/').split('?')[0];

  // API routes are handled by Express (it ends the response itself).
  if (url === '/api' || url.startsWith('/api/')) {
    return app(req, res);
  }

  const dir = consoleDir();
  let file = path.join(dir, url === '/' ? 'index.html' : url);
  // Hash routing needs no SPA rewrites, but a deep link must still load the
  // console, so anything that is not a real file falls back to index.html.
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    file = path.join(dir, 'index.html');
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

  res.statusCode = 404;
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.end('<h1>Admin console not built</h1><p>Run <code>npm run build</code>.</p>');
  return undefined;
}
