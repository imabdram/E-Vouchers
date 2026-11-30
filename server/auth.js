import crypto from 'node:crypto';
import { promisify } from 'node:util';
import { query } from './db.js';
import { env } from './env.js';
import { HttpError } from './lib/errors.js';

const scrypt = promisify(crypto.scrypt);
const COOKIE_NAME = 'ev_session';
const SCRYPT_N = 16384;
const SCRYPT_R = 8;
const SCRYPT_P = 1;
const KEY_LENGTH = 64;
const SESSION_CACHE_MS = Number(process.env.SESSION_CACHE_MS || 30_000);

// Sessions are checked on every request. A short in-process cache avoids a
// Neon round-trip on repeat page loads; every revocation clears it.
const sessionCache = new Map();

export async function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const key = await scrypt(password, salt, KEY_LENGTH, {
    N: SCRYPT_N,
    r: SCRYPT_R,
    p: SCRYPT_P,
    maxmem: 64 * 1024 * 1024,
  });
  return [
    'scrypt',
    SCRYPT_N,
    SCRYPT_R,
    SCRYPT_P,
    salt.toString('base64'),
    key.toString('base64'),
  ].join('$');
}

export async function verifyPassword(password, stored) {
  try {
    const [algorithm, n, r, p, salt, hash] = String(stored).split('$');
    if (algorithm !== 'scrypt') return false;
    const expected = Buffer.from(hash, 'base64');
    const actual = await scrypt(password, Buffer.from(salt, 'base64'), expected.length, {
      N: Number(n),
      r: Number(r),
      p: Number(p),
      maxmem: 64 * 1024 * 1024,
    });
    return expected.length === actual.length && crypto.timingSafeEqual(expected, actual);
  } catch {
    return false;
  }
}

export function randomToken(bytes = 32) {
  return crypto.randomBytes(bytes).toString('base64url');
}

export function sha256(value) {
  return crypto.createHash('sha256').update(value).digest('hex');
}

export function publicUser(row) {
  return {
    id: row.id,
    username: row.username,
    email: row.email,
    role: row.role,
    isActive: row.is_active,
    mustChangePassword: row.must_change_password,
    createdAt: row.created_at,
    lastLoginAt: row.last_login_at,
  };
}

export function setSessionCookie(res, token) {
  res.cookie(COOKIE_NAME, token, {
    httpOnly: true,
    sameSite: 'lax',
    secure: env.cookieSecure,
    path: '/',
    maxAge: env.sessionDays * 24 * 60 * 60 * 1000,
  });
}

export function clearSessionCookie(res) {
  res.clearCookie(COOKIE_NAME, { path: '/' });
}

export async function createSession(userId, req) {
  const token = randomToken();
  const tokenHash = sha256(token);
  const expiresAt = new Date(Date.now() + env.sessionDays * 24 * 60 * 60 * 1000);
  const ip = String(req.ip || '').replace(/^::ffff:/, '') || null;
  await query(
    `insert into sessions (user_id, token_hash, expires_at, user_agent, ip)
     values ($1, $2, $3, $4, $5)`,
    [userId, tokenHash, expiresAt, req.get('user-agent')?.slice(0, 300) || null, ip],
  );
  return { token, tokenHash, expiresAt };
}

export function tokenFromRequest(req) {
  const header = req.get('authorization') || '';
  if (header.toLowerCase().startsWith('bearer ')) {
    return header.slice(7).trim();
  }
  return req.cookies?.[COOKIE_NAME] || null;
}

function sessionQuery() {
  return `select u.*, s.id as session_id, s.token_hash, s.expires_at
          from sessions s
          join users u on u.id = s.user_id
          where s.token_hash = $1
            and s.expires_at > now()
          limit 1`;
}

export async function requireAuth(req, res, next) {
  try {
    const token = tokenFromRequest(req);
    if (!token) throw new HttpError(401, 'Sign in is required.');
    const tokenHash = sha256(token);
    const now = Date.now();
    const hit = sessionCache.get(tokenHash);
    let row = hit && hit.expiresAt > now ? hit.row : null;
    if (!row) {
      const result = await query(sessionQuery(), [tokenHash]);
      row = result.rows[0];
      if (row) {
        sessionCache.set(tokenHash, { row, expiresAt: now + SESSION_CACHE_MS });
      }
    }
    if (!row) throw new HttpError(401, 'Your session has expired. Sign in again.');
    if (!row.is_active) {
      sessionCache.delete(tokenHash);
      throw new HttpError(403, 'This account is inactive.');
    }

    req.user = publicUser(row);
    req.session = { id: row.session_id, tokenHash };
    req.authToken = token;
    // Best-effort, low-frequency last-seen update. Not awaited: it must not add
    // a database round-trip to every request.
    query(
      'update sessions set last_seen_at = now() where id = $1 and last_seen_at < now() - interval \'1 hour\'',
      [row.session_id],
    ).catch(() => {});
    next();
  } catch (error) {
    next(error);
  }
}

export function requireAdmin(req, res, next) {
  requireAuth(req, res, (error) => {
    if (error) return next(error);
    if (req.user.role !== 'admin') {
      return next(new HttpError(403, 'Administrator access is required.'));
    }
    next();
  });
}

export async function revokeSession(sessionId) {
  await query('delete from sessions where id = $1', [sessionId]);
  sessionCache.clear();
}

export async function revokeUserSessions(userId, keepSessionId = null) {
  if (keepSessionId) {
    await query('delete from sessions where user_id = $1 and id <> $2', [userId, keepSessionId]);
  } else {
    await query('delete from sessions where user_id = $1', [userId]);
  }
  sessionCache.clear();
}

export async function createPasswordResetToken(userId) {
  const token = randomToken(32);
  const tokenHash = sha256(token);
  const expiresAt = new Date(Date.now() + 30 * 60 * 1000);
  await query(
    'update password_reset_tokens set used_at = now() where user_id = $1 and used_at is null',
    [userId],
  );
  await query(
    'insert into password_reset_tokens (user_id, token_hash, expires_at) values ($1, $2, $3)',
    [userId, tokenHash, expiresAt],
  );
  return { token, expiresAt };
}

export async function consumePasswordResetToken(token) {
  const tokenHash = sha256(token);
  const result = await query(
    `update password_reset_tokens
     set used_at = now()
     where token_hash = $1 and used_at is null and expires_at > now()
     returning user_id`,
    [tokenHash],
  );
  return result.rows[0]?.user_id || null;
}
