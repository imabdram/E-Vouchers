import { app } from './app.js';
import { env } from './env.js';
import { closePool, query } from './db.js';

// Neon pays an SSL/TLS and compute wake-up cost per new connection. Opening
// the pool up front means the first sign-in does not pay it for every query.
async function warmPool() {
  const started = Date.now();
  await Promise.all(Array.from({ length: 5 }, () => query('select 1')));
  console.log(`[db] pool warm in ${Date.now() - started}ms`);
}

try {
  await warmPool();
} catch (error) {
  console.error('[db] warm-up failed; starting anyway:', error.message);
}

const server = app.listen(env.port, () => {
  console.log(`E-Vouchers API listening on ${env.appOrigin} (port ${env.port})`);
});

// Neon suspends an idle compute after a few minutes; the next sign-in then
// pays a multi-second cold start. A light query every four minutes keeps the
// production branch warm. Set DB_KEEPALIVE=false to trade latency for credits.
let keepalive = null;
if (process.env.DB_KEEPALIVE !== 'false') {
  const ping = () => {
    query('select 1').catch((error) => console.error('[keepalive]', error.message));
  };
  ping();
  keepalive = setInterval(ping, 4 * 60 * 1000);
  console.log('[db] keepalive every 4 minutes (DB_KEEPALIVE=false to disable)');
}

async function shutdown(signal) {
  console.log(`[server] ${signal} received, shutting down`);
  if (keepalive) clearInterval(keepalive);
  server.close(async () => {
    await closePool();
    process.exit(0);
  });
  setTimeout(() => process.exit(1), 10_000).unref();
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
