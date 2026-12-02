import { Router } from 'express';
import { z } from 'zod';
import { query } from '../db.js';
import {
  hashPassword,
  publicUser,
  requireAdmin,
  revokeUserSessions,
} from '../auth.js';
import { logAudit } from '../lib/audit.js';
import { resolveRange } from '../lib/dates.js';
import { HttpError, asyncHandler } from '../lib/errors.js';
import { generatePassword, passwordProblem } from '../lib/passwords.js';
import { realtimeEnabled, sealDashboardQuery } from '../realtime.js';
import { cached, invalidate } from '../lib/cache.js';

export const adminRouter = Router();
adminRouter.use(requireAdmin);

const usernameSchema = z
  .string()
  .trim()
  .min(3)
  .max(32)
  .regex(/^[A-Za-z0-9._-]+$/, 'Username can use letters, numbers, dots, dashes and underscores.');

const emailSchema = z
  .string()
  .trim()
  .max(254)
  .email('Enter a valid email address.');

const optionalEmail = z.union([emailSchema, z.literal(''), z.null()]).optional();

function money(value) {
  return Number(value || 0);
}

function publicUserRow(row) {
  return {
    ...publicUser(row),
    evoucherTotal: money(row.evoucher_total),
    evoucherCount: Number(row.evoucher_count || 0),
    saleTotal: money(row.sale_total),
    saleCount: Number(row.sale_count || 0),
  };
}

function rangeOf(req) {
  return resolveRange(req.query);
}

// ---------------------------------------------------------------- overview
adminRouter.get('/overview', asyncHandler(async (req, res) => {
  const range = rangeOf(req);
  const params = [range.startUtc, range.endUtc, range.timeZone];
  const cacheKey = `overview:${range.from}:${range.to}:${range.timeZone}`;

  const data = await cached(cacheKey, 10_000, async () => {
    const [totals, daily, recent] = await Promise.all([
      query(
        `select
           (select count(*)::int from users where role = 'user') as total_users,
           (select count(*)::int from users where role = 'user' and is_active) as active_users,
           coalesce(sum(amount) filter (where kind = 'evoucher'), 0)::text as evoucher_total,
           count(*) filter (where kind = 'evoucher')::int as evoucher_count,
           coalesce(sum(amount) filter (where kind = 'sale'), 0)::text as sale_total,
           count(*) filter (where kind = 'sale')::int as sale_count
         from transactions
         where occurred_at >= $1 and occurred_at < $2`,
        [range.startUtc, range.endUtc],
      ),
      query(
        `select to_char((occurred_at at time zone $3)::date, 'YYYY-MM-DD') as day,
                kind,
                count(*)::int as count,
                sum(amount)::text as total
         from transactions
         where occurred_at >= $1 and occurred_at < $2
         group by 1, 2
         order by 1`,
        params,
      ),
      query(
        `select t.id, t.kind, t.amount::text as amount, t.occurred_at,
                t.transaction_ref, t.source, u.username
         from transactions t
         join users u on u.id = t.user_id
         where t.occurred_at >= $1 and t.occurred_at < $2
         order by t.occurred_at desc
         limit 8`,
        [range.startUtc, range.endUtc],
      ),
    ]);

    const row = totals.rows[0];
    return {
      range: { from: range.from, to: range.to, timezone: range.timeZone },
      users: { total: row.total_users, active: row.active_users },
      evoucher: { total: money(row.evoucher_total), count: row.evoucher_count },
      sale: { total: money(row.sale_total), count: row.sale_count },
      daily: daily.rows.map((r) => ({
        day: r.day,
        kind: r.kind,
        count: r.count,
        total: money(r.total),
      })),
      recent: recent.rows.map((r) => ({
        ...r,
        amount: money(r.amount),
      })),
    };
  });

  res.json(data);
}));

// ------------------------------------------------------------------- users
adminRouter.get('/users', asyncHandler(async (req, res) => {
  const range = rangeOf(req);
  const search = String(req.query.search || '').trim();
  const status = String(req.query.status || '').trim();
  const like = `%${search}%`;
  const cacheKey = `users:${range.from}:${range.to}:${search}:${status}`;

  const result = await cached(cacheKey, 8_000, () => query(
    `select u.id, u.username, u.email, u.role, u.is_active,
            u.must_change_password, u.created_at, u.last_login_at,
            coalesce(e.total, 0)::text as evoucher_total,
            coalesce(e.count, 0)::int as evoucher_count,
            coalesce(s.total, 0)::text as sale_total,
            coalesce(s.count, 0)::int as sale_count
     from users u
     left join (
       select user_id, sum(amount) as total, count(*) as count
       from transactions
       where kind = 'evoucher' and occurred_at >= $1 and occurred_at < $2
       group by user_id
     ) e on e.user_id = u.id
     left join (
       select user_id, sum(amount) as total, count(*) as count
       from transactions
       where kind = 'sale' and occurred_at >= $1 and occurred_at < $2
       group by user_id
     ) s on s.user_id = u.id
     where u.role = 'user'
       and ($3 = '' or u.username::text ilike $3 or coalesce(u.email::text, '') ilike $3)
       and ($4 = '' or ($4 = 'active' and u.is_active) or ($4 = 'inactive' and not u.is_active))
     order by u.created_at desc`,
    [range.startUtc, range.endUtc, like, status],
  ));

  res.json({
    range: { from: range.from, to: range.to },
    users: result.rows.map(publicUserRow),
  });
}));

const createUserSchema = z.object({
  username: usernameSchema,
  email: optionalEmail,
  password: z.string().max(200).optional(),
});

adminRouter.post('/users', asyncHandler(async (req, res) => {
  const parsed = createUserSchema.safeParse(req.body);
  if (!parsed.success) {
    throw new HttpError(400, parsed.error.issues[0]?.message || 'Invalid user details.');
  }
  const username = parsed.data.username.trim();
  const email = parsed.data.email && parsed.data.email !== '' ? parsed.data.email.trim().toLowerCase() : null;
  const password = parsed.data.password || generatePassword();
  const problem = passwordProblem(password);
  if (problem) throw new HttpError(400, problem);

  const hash = await hashPassword(password);
  let row;
  try {
    const result = await query(
      `insert into users (username, email, password_hash, role, is_active, must_change_password, created_by)
       values ($1, $2, $3, 'user', true, true, $4)
       returning *`,
      [username, email, hash, req.user.id],
    );
    row = result.rows[0];
  } catch (error) {
    if (error?.code === '23505') {
      throw new HttpError(409, 'That username or email is already in use.');
    }
    throw error;
  }

  await logAudit(req.user.id, 'user.create', row.id, { username, email });
  invalidate();
  res.status(201).json({ user: publicUser(row), tempPassword: password });
}));

const updateUserSchema = z.object({
  email: optionalEmail,
  isActive: z.boolean().optional(),
});

adminRouter.patch('/users/:id', asyncHandler(async (req, res) => {
  const parsed = updateUserSchema.safeParse(req.body);
  if (!parsed.success) {
    throw new HttpError(400, parsed.error.issues[0]?.message || 'Invalid changes.');
  }
  const { email, isActive } = parsed.data;
  if (email === undefined && isActive === undefined) {
    throw new HttpError(400, 'Nothing to update.');
  }

  const target = await query("select * from users where id = $1 and role = 'user'", [req.params.id]);
  if (!target.rows[0]) throw new HttpError(404, 'User not found.');

  const sets = [];
  const values = [];
  let index = 1;
  if (email !== undefined) {
    const clean = email === null || email === '' ? null : email.trim().toLowerCase();
    sets.push(`email = $${index++}`);
    values.push(clean);
  }
  if (isActive !== undefined) {
    sets.push(`is_active = $${index++}`);
    values.push(isActive);
  }
  values.push(req.params.id);
  const result = await query(
    `update users set ${sets.join(', ')} where id = $${index} returning *`,
    values,
  );

  if (isActive === false) await revokeUserSessions(req.params.id);
  await logAudit(req.user.id, 'user.update', req.params.id, { email, isActive });
  invalidate();
  res.json({ user: publicUser(result.rows[0]) });
}));

adminRouter.post('/users/:id/reset-password', asyncHandler(async (req, res) => {
  const target = await query("select * from users where id = $1 and role = 'user'", [req.params.id]);
  if (!target.rows[0]) throw new HttpError(404, 'User not found.');

  const tempPassword = generatePassword();
  const hash = await hashPassword(tempPassword);
  await query(
    'update users set password_hash = $1, must_change_password = true where id = $2',
    [hash, req.params.id],
  );
  await revokeUserSessions(req.params.id);
  await logAudit(req.user.id, 'user.reset_password', req.params.id);
  invalidate();
  res.json({ ok: true, tempPassword });
}));

adminRouter.get('/users/:id', asyncHandler(async (req, res) => {
  const target = await query("select * from users where id = $1 and role = 'user'", [req.params.id]);
  if (!target.rows[0]) throw new HttpError(404, 'User not found.');

  const totals = await query(
    `select kind, count(*)::int as count, coalesce(sum(amount), 0)::text as total
     from transactions where user_id = $1 group by kind`,
    [req.params.id],
  );
  const recent = await query(
    `select id, kind, amount::text as amount, occurred_at, transaction_ref, source
     from transactions where user_id = $1 order by occurred_at desc limit 20`,
    [req.params.id],
  );

  const byKind = Object.fromEntries(totals.rows.map((r) => [r.kind, r]));
  res.json({
    user: publicUser(target.rows[0]),
    totals: {
      evoucher: {
        count: byKind.evoucher?.count || 0,
        total: money(byKind.evoucher?.total),
      },
      sale: {
        count: byKind.sale?.count || 0,
        total: money(byKind.sale?.total),
      },
    },
    recent: recent.rows.map((r) => ({ ...r, amount: money(r.amount) })),
  });
}));

// ----------------------------------------------------------------- reports
adminRouter.get('/reports', asyncHandler(async (req, res) => {
  const range = rangeOf(req);
  const userId = String(req.query.userId || '').trim() || null;
  const kind = String(req.query.kind || '').trim();
  const granularity = ['day', 'week', 'month'].includes(String(req.query.granularity))
    ? String(req.query.granularity)
    : 'day';

  if (userId) {
    const found = await query("select id from users where id = $1 and role = 'user'", [userId]);
    if (!found.rows[0]) throw new HttpError(404, 'User not found.');
  }

  const params = [range.startUtc, range.endUtc, range.timeZone, granularity];
  const conditions = ['occurred_at >= $1', 'occurred_at < $2'];
  if (userId) {
    params.push(userId);
    conditions.push(`user_id = $${params.length}`);
  }
  if (kind === 'evoucher' || kind === 'sale') {
    params.push(kind);
    conditions.push(`kind = $${params.length}`);
  }
  const where = conditions.join(' and ');

  const totalParams = [range.startUtc, range.endUtc];
  const totalConds = ['occurred_at >= $1', 'occurred_at < $2'];
  if (userId) {
    totalParams.push(userId);
    totalConds.push(`user_id = $${totalParams.length}`);
  }
  if (kind === 'evoucher' || kind === 'sale') {
    totalParams.push(kind);
    totalConds.push(`kind = $${totalParams.length}`);
  }
  const txParams = [...totalParams];
  const txLimit = Math.min(
    Math.max(Number(req.query.limit) || 200, 1),
    2000,
  );
  txParams.push(txLimit);
  const cacheKey = `reports:${range.from}:${range.to}:${userId || ''}:${kind}:${granularity}:${txLimit}`;
  const payload = await cached(cacheKey, 8_000, async () => {
    // Ranking rows: one per customer for the chosen period. Sales messages
    // carry the buyer's number; vouchers carry the payer, so both are listed
    // but only sales are marked as customers.
    const customerParams = [...totalParams];
    const customerWhere = totalConds.join(' and ');
    const [totalsClean, series, tx, customers, perUser] = await Promise.all([
      query(
        `select kind, count(*)::int as count, coalesce(sum(amount), 0)::text as total
         from transactions where ${totalConds.join(' and ')} group by kind`,
        totalParams,
      ),
      query(
        `select to_char(date_trunc($4, (occurred_at at time zone $3))::date, 'YYYY-MM-DD') as bucket,
                kind,
                count(*)::int as count,
                sum(amount)::text as total
         from transactions
         where ${where}
         group by 1, 2
         order by 1`,
        params,
      ),
      query(
        `select t.id, t.kind, t.amount::text as amount, t.occurred_at,
                t.transaction_ref, t.source, t.customer, t.customer_name, u.username
         from transactions t
         join users u on u.id = t.user_id
         where ${totalConds.map((c) => `t.${c}`).join(' and ')}
         order by t.occurred_at desc
         limit $${txParams.length}`,
        txParams,
      ),
      query(
        `select coalesce(nullif(customer, ''), nullif(customer_name, ''), 'unknown') as customer_key,
                max(customer_name) filter (where customer_name <> '') as customer_name,
                max(customer) filter (where customer <> '') as customer,
                count(*)::int as count,
                coalesce(sum(amount), 0)::text as total,
                max(occurred_at) as last_at
         from transactions
         where ${customerWhere}
         group by 1
         order by sum(amount) desc
         limit 50`,
        customerParams,
      ),
      userId
        ? Promise.resolve({ rows: [] })
        : query(
            `select u.id, u.username, u.is_active,
                    count(*) filter (where t.kind = 'sale')::int as sale_count,
                    coalesce(sum(t.amount) filter (where t.kind = 'sale'), 0)::text as sale_total,
                    count(*) filter (where t.kind = 'evoucher')::int as evoucher_count,
                    coalesce(sum(t.amount) filter (where t.kind = 'evoucher'), 0)::text as evoucher_total
             from transactions t
             join users u on u.id = t.user_id
             where ${totalConds.map((c) => `t.${c}`).join(' and ')}
             group by u.id, u.username, u.is_active
             order by sum(t.amount) filter (where t.kind = 'sale') desc nulls last
             limit 50`,
            totalParams,
          ),
    ]);
    const byKind = Object.fromEntries(totalsClean.rows.map((r) => [r.kind, r]));
    return {
      range: { from: range.from, to: range.to, timezone: range.timeZone },
      filters: { userId, kind: kind || null, granularity, limit: txLimit },
      totals: {
        evoucher: { count: byKind.evoucher?.count || 0, total: money(byKind.evoucher?.total) },
        sale: { count: byKind.sale?.count || 0, total: money(byKind.sale?.total) },
      },
      series: series.rows.map((r) => ({
        bucket: r.bucket,
        kind: r.kind,
        count: r.count,
        total: money(r.total),
      })),
      customers: customers.rows.map((r) => ({
        key: r.customer_key,
        name: r.customer_name || '',
        number: r.customer || '',
        count: r.count,
        total: money(r.total),
        lastAt: r.last_at,
      })),
      perUser: perUser.rows.map((r) => ({
        id: r.id,
        username: r.username,
        isActive: r.is_active,
        saleCount: r.sale_count,
        saleTotal: money(r.sale_total),
        evoucherCount: r.evoucher_count,
        evoucherTotal: money(r.evoucher_total),
      })),
      transactions: tx.rows.map((r) => ({ ...r, amount: money(r.amount) })),
    };
  });

  res.json(payload);
}));

// -------------------------------------------------------------- audit log
adminRouter.get('/audit', asyncHandler(async (req, res) => {
  const result = await query(
    `select a.id, a.action, a.detail, a.created_at,
            actor.username as actor, target.username as target
     from audit_logs a
     left join users actor on actor.id = a.actor_id
     left join users target on target.id = a.target_user_id
     order by a.created_at desc
     limit 100`,
  );
  res.json({ entries: result.rows });
}));

// --------------------------------------------------------------- realtime
adminRouter.get('/live', (req, res) => {
  res.json({ enabled: realtimeEnabled(), url: process.env.NEON_REALTIME_URL || null });
});

adminRouter.post('/live/dashboard', asyncHandler(async (req, res) => {
  const range = rangeOf(req);
  const sealed = await sealDashboardQuery(range);
  if (!sealed) {
    return res.status(503).json({ error: 'Live updates are not configured.' });
  }
  res.json({ sealed });
}));
