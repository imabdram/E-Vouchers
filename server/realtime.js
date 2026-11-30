import { createRealtime, pgParam, rawSql } from '@neon/realtime/server';
import { env } from './env.js';

let instance = null;

export function realtimeEnabled() {
  return Boolean(env.realtimeSecret && env.realtimeUrl);
}

export function realtimeServer() {
  if (!realtimeEnabled()) return null;
  if (!instance) {
    instance = createRealtime({
      secret: env.realtimeSecret,
      db: env.databaseName,
      debugMode: !env.isProd,
    });
  }
  return instance;
}

/**
 * Daily totals for the admin dashboard, sealed for a date range. The browser
 * can only subscribe to this exact query, never to arbitrary SQL.
 */
export async function sealDashboardQuery(range) {
  const realtime = realtimeServer();
  if (!realtime) return null;
  const query = rawSql(
    `select to_char((occurred_at at time zone $3)::date, 'YYYY-MM-DD') as day,
            kind,
            count(*)::int as count,
            sum(amount)::text as total
     from transactions
     where occurred_at >= $1 and occurred_at < $2
     group by 1, 2
     order by 1`,
    [
      pgParam.timestamptz(range.startUtc),
      pgParam.timestamptz(range.endUtc),
      pgParam.text('text', range.timeZone),
    ],
  );
  return realtime.seal({ query });
}
