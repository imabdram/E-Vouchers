/**
 * End-to-end smoke test against a running API.
 *
 * Usage:
 *   SMOKE_ADMIN_USER=admin SMOKE_ADMIN_PASS=... node server/scripts/smoke.js
 *
 * It creates two temporary users, pushes vouchers and sales, checks isolation,
 * deactivation and password reset, then removes its own data. Exit code 0 means
 * every assertion passed.
 */
import dotenv from 'dotenv';
import pg from 'pg';

dotenv.config({ path: '.env.local' });
dotenv.config({ path: '.env' });

const base = process.env.SMOKE_BASE_URL || 'http://localhost:8787';
const adminUser = process.env.SMOKE_ADMIN_USER;
const adminPass = process.env.SMOKE_ADMIN_PASS;
if (!adminUser || !adminPass) {
  console.error('Set SMOKE_ADMIN_USER and SMOKE_ADMIN_PASS.');
  process.exit(1);
}

const suffix = Date.now().toString(36);
const userA = `smoke_a_${suffix}`;
const userB = `smoke_b_${suffix}`;
let createdIds = [];
let passed = 0;
let cookie = null;

function ok(label, condition, detail = '') {
  if (!condition) throw new Error(`${label} failed ${detail}`);
  passed++;
  console.log(`[smoke] PASS ${label}`);
}

async function call(path, { method = 'GET', body, token, useCookie = false } = {}) {
  const headers = { Accept: 'application/json' };
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (token) headers.Authorization = `Bearer ${token}`;
  if (useCookie && cookie) headers.Cookie = cookie;
  if (token) headers['X-Client'] = 'android';
  const response = await fetch(`${base}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { status: response.status, json, text, headers: response.headers };
}

async function adminLogin() {
  const response = await call('/api/auth/login', {
    method: 'POST',
    body: { username: adminUser, password: adminPass },
  });
  ok('admin login', response.status === 200, response.text);
  const setCookie = response.headers.getSetCookie?.() || [];
  cookie = setCookie.map((line) => line.split(';')[0]).join('; ');
  ok('admin session cookie', cookie.includes('ev_session='));
}

async function createUser(username, email) {
  const response = await call('/api/admin/users', {
    method: 'POST',
    useCookie: true,
    body: { username, email },
  });
  ok(`create ${username}`, response.status === 201, response.text);
  createdIds.push(response.json.user.id);
  return response.json;
}

async function userLogin(username, password) {
  const response = await call('/api/auth/login', {
    method: 'POST',
    body: { username, password, client: 'android' },
  });
  ok(`login ${username}`, response.status === 200, response.text);
  return response.json;
}

const db = new pg.Client({ connectionString: process.env.DATABASE_URL_UNPOOLED || process.env.DATABASE_URL });

try {
  await db.connect();
  await adminLogin();

  const accountA = await createUser(userA, `${userA}@example.com`);
  const accountB = await createUser(userB, `${userB}@example.com`);

  const sessionA = await userLogin(userA, accountA.tempPassword);

  const push = await call('/api/sync/transactions', {
    method: 'POST',
    token: sessionA.token,
    body: {
      transactions: [
        {
          kind: 'evoucher',
          externalId: `smoke:${suffix}:v1`,
          transactionRef: `REF${suffix}1`,
          amount: 12.5,
          occurredAt: '2026-11-29T05:00:00Z',
          customer: '252710000040',
          customerName: 'mfsuser',
          source: 'sms',
        },
        {
          kind: 'sale',
          externalId: `smoke:${suffix}:s1`,
          amount: 0.5,
          occurredAt: '2026-11-29T08:15:00Z',
          customer: '717964546',
          source: 'sms',
        },
      ],
    },
  });
  ok('sync inserts', push.status === 200 && push.json.inserted === 2, push.text);

  const duplicate = await call('/api/sync/transactions', {
    method: 'POST',
    token: sessionA.token,
    body: {
      transactions: [
        {
          kind: 'evoucher',
          externalId: `smoke:${suffix}:v1-other-id`,
          transactionRef: `REF${suffix}1`,
          amount: 12.5,
          occurredAt: '2026-11-29T05:00:00Z',
        },
      ],
    },
  });
  ok('duplicate receipt is ignored', duplicate.json.inserted === 0 && duplicate.json.duplicates === 1, duplicate.text);

  const summaryA = await call('/api/me/summary?range=month', { token: sessionA.token });
  ok(
    'own totals are correct',
    summaryA.json.evoucher.total === 12.5 &&
      summaryA.json.evoucher.count === 1 &&
      summaryA.json.sale.total === 0.5 &&
      summaryA.json.sale.count === 1,
    summaryA.text,
  );

  const sessionB = await userLogin(userB, accountB.tempPassword);
  const summaryB = await call('/api/me/summary?range=month', { token: sessionB.token });
  ok('user B sees no user A data', summaryB.json.evoucher.total === 0 && summaryB.json.sale.total === 0, summaryB.text);

  const forbidden = await call('/api/admin/users', { token: sessionA.token });
  ok('user cannot call admin API', forbidden.status === 403);

  const report = await call(`/api/admin/reports?from=2026-11-01&to=2026-11-29&userId=${accountA.user.id}`, {
    useCookie: true,
  });
  ok(
    'admin individual report',
    report.json.totals.evoucher.total === 12.5 && report.json.totals.sale.total === 0.5,
    report.text,
  );

  const reset = await call(`/api/admin/users/${accountA.user.id}/reset-password`, {
    method: 'POST',
    useCookie: true,
  });
  ok('admin reset returns a temp password', reset.status === 200 && reset.json.tempPassword?.length >= 8);

  const oldSession = await call('/api/me/summary', { token: sessionA.token });
  ok('reset revoked old sessions', oldSession.status === 401, oldSession.text);

  const relogin = await userLogin(userA, reset.json.tempPassword);
  ok('temp password logs in', relogin.user.mustChangePassword === true);

  const change = await call('/api/auth/change-password', {
    method: 'POST',
    token: relogin.token,
    body: { currentPassword: reset.json.tempPassword, newPassword: 'SmokePass!2026' },
  });
  ok('password change succeeds', change.status === 200, change.text);

  const reLoginNew = await userLogin(userA, 'SmokePass!2026');
  ok('new password works', reLoginNew.token.length > 20);

  await call(`/api/admin/users/${accountB.user.id}`, {
    method: 'PATCH',
    useCookie: true,
    body: { isActive: false },
  });
  const inactive = await call('/api/auth/login', {
    method: 'POST',
    body: { username: userB, password: accountB.tempPassword, client: 'android' },
  });
  ok('inactive account cannot log in', inactive.status === 403, inactive.text);

  const audit = await call('/api/admin/audit', { useCookie: true });
  ok('audit log records admin actions', Array.isArray(audit.json.entries) && audit.json.entries.length > 0);

  console.log(`\n[smoke] ALL ${passed} CHECKS PASSED`);
} catch (error) {
  console.error('\n[smoke] FAILED', error);
  process.exitCode = 1;
} finally {
  try {
    if (createdIds.length) {
      await db.query('delete from transactions where user_id = any($1::uuid[])', [createdIds]);
      await db.query('delete from sessions where user_id = any($1::uuid[])', [createdIds]);
      await db.query('delete from password_reset_tokens where user_id = any($1::uuid[])', [createdIds]);
      await db.query('delete from audit_logs where target_user_id = any($1::uuid[])', [createdIds]);
      await db.query('delete from users where id = any($1::uuid[])', [createdIds]);
    }
  } catch (error) {
    console.error('[smoke] cleanup failed', error.message);
  }
  await db.end();
}
