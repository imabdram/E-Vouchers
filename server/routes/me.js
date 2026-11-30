import { Router } from 'express';
import { query } from '../db.js';
import { requireAuth } from '../auth.js';
import { asyncHandler } from '../lib/errors.js';
import { resolveRange } from '../lib/dates.js';

export const meRouter = Router();
meRouter.use(requireAuth);

const money = (value) => Number(value || 0);

meRouter.get('/summary', asyncHandler(async (req, res) => {
  const range = resolveRange(req.query);

  const totals = await query(
    `select kind, count(*)::int as count, coalesce(sum(amount), 0)::text as total
     from transactions
     where user_id = $1 and occurred_at >= $2 and occurred_at < $3
     group by kind`,
    [req.user.id, range.startUtc, range.endUtc],
  );

  const daily = await query(
    `select to_char((occurred_at at time zone $4)::date, 'YYYY-MM-DD') as day,
            kind, count(*)::int as count, sum(amount)::text as total
     from transactions
     where user_id = $1 and occurred_at >= $2 and occurred_at < $3
     group by 1, 2
     order by 1`,
    [req.user.id, range.startUtc, range.endUtc, range.timeZone],
  );

  const byKind = Object.fromEntries(totals.rows.map((r) => [r.kind, r]));
  res.json({
    range: { from: range.from, to: range.to, timezone: range.timeZone },
    evoucher: { count: byKind.evoucher?.count || 0, total: money(byKind.evoucher?.total) },
    sale: { count: byKind.sale?.count || 0, total: money(byKind.sale?.total) },
    daily: daily.rows.map((r) => ({
      day: r.day,
      kind: r.kind,
      count: r.count,
      total: money(r.total),
    })),
  });
}));

meRouter.get('/transactions', asyncHandler(async (req, res) => {
  const range = resolveRange(req.query);
  const kind = ['evoucher', 'sale'].includes(String(req.query.kind)) ? String(req.query.kind) : null;
  const limit = Math.min(Math.max(Number(req.query.limit) || 200, 1), 1000);

  const params = [req.user.id, range.startUtc, range.endUtc];
  let kindSql = '';
  if (kind) {
    params.push(kind);
    kindSql = `and kind = $${params.length}`;
  }
  params.push(limit);

  const result = await query(
    `select id, kind, external_id, transaction_ref, amount::text as amount,
            occurred_at, customer, customer_name, source
     from transactions
     where user_id = $1 and occurred_at >= $2 and occurred_at < $3 ${kindSql}
     order by occurred_at desc
     limit $${params.length}`,
    params,
  );

  res.json({
    range: { from: range.from, to: range.to },
    transactions: result.rows.map((r) => ({ ...r, amount: money(r.amount) })),
  });
}));
