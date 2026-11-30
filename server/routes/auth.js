import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { z } from 'zod';
import { query } from '../db.js';
import {
  clearSessionCookie,
  consumePasswordResetToken,
  createPasswordResetToken,
  createSession,
  hashPassword,
  publicUser,
  requireAuth,
  revokeSession,
  revokeUserSessions,
  setSessionCookie,
  verifyPassword,
} from '../auth.js';
import { env } from '../env.js';
import { sendPasswordResetEmail } from '../email.js';
import { HttpError, asyncHandler } from '../lib/errors.js';
import { passwordProblem } from '../lib/passwords.js';

export const authRouter = Router();

const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: { error: 'Too many sign-in attempts. Try again in a few minutes.' },
});

const forgotLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  limit: 8,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: { error: 'Too many reset requests. Try again later.' },
});

const loginSchema = z.object({
  username: z.string().trim().min(1).max(64),
  password: z.string().min(1).max(200),
  client: z.enum(['web', 'android']).optional(),
});

authRouter.post('/login', loginLimiter, asyncHandler(async (req, res) => {
  const parsed = loginSchema.safeParse(req.body);
  if (!parsed.success) throw new HttpError(400, 'Enter your username and password.');
  const { username, password, client } = parsed.data;

  const result = await query('select * from users where username = $1 limit 1', [username]);
  const user = result.rows[0];
  const valid = user ? await verifyPassword(password, user.password_hash) : false;

  if (!user || !valid) {
    throw new HttpError(401, 'Invalid username or password.');
  }
  if (!user.is_active) {
    throw new HttpError(403, 'This account is inactive. Contact the administrator.');
  }

  const [, session] = await Promise.all([
    query('update users set last_login_at = now() where id = $1', [user.id]),
    createSession(user.id, req),
  ]);

  const wantsToken = client === 'android' || req.get('x-client') === 'android';
  if (wantsToken) {
    return res.json({
      token: session.token,
      expiresAt: session.expiresAt,
      user: publicUser({ ...user, last_login_at: new Date() }),
    });
  }

  setSessionCookie(res, session.token);
  return res.json({ user: publicUser({ ...user, last_login_at: new Date() }) });
}));

authRouter.get('/me', requireAuth, (req, res) => {
  res.json({ user: req.user });
});

authRouter.post('/logout', requireAuth, asyncHandler(async (req, res) => {
  await revokeSession(req.session.id);
  clearSessionCookie(res);
  res.status(204).end();
}));

const changePasswordSchema = z.object({
  currentPassword: z.string().min(1).max(200),
  newPassword: z.string().min(1).max(200),
});

authRouter.post('/change-password', requireAuth, asyncHandler(async (req, res) => {
  const parsed = changePasswordSchema.safeParse(req.body);
  if (!parsed.success) throw new HttpError(400, 'Current and new passwords are required.');
  const problem = passwordProblem(parsed.data.newPassword);
  if (problem) throw new HttpError(400, problem);

  const result = await query('select password_hash from users where id = $1', [req.user.id]);
  const valid = await verifyPassword(parsed.data.currentPassword, result.rows[0]?.password_hash || '');
  if (!valid) throw new HttpError(400, 'Your current password is not correct.');

  const hash = await hashPassword(parsed.data.newPassword);
  await query(
    'update users set password_hash = $1, must_change_password = false where id = $2',
    [hash, req.user.id],
  );
  await revokeUserSessions(req.user.id, req.session.id);
  res.json({ ok: true });
}));

const forgotSchema = z.object({
  email: z.string().trim().min(3).max(254),
});

authRouter.post('/forgot-password', forgotLimiter, asyncHandler(async (req, res) => {
  const parsed = forgotSchema.safeParse(req.body);
  // Always answer the same way: never reveal whether an address is registered.
  const generic = {
    ok: true,
    message:
      'If that email belongs to an active account, a reset link has been sent. '
      + 'If there is no email on the account, contact the administrator.',
  };

  if (!parsed.success) return res.json(generic);

  const result = await query(
    `select id, username, email from users
     where email is not null and email = $1 and is_active = true
     limit 1`,
    [parsed.data.email],
  );
  const user = result.rows[0];
  if (!user) return res.json(generic);

  const reset = await createPasswordResetToken(user.id);
  let emailResult = null;
  try {
    emailResult = await sendPasswordResetEmail({
      to: user.email,
      username: user.username,
      token: reset.token,
    });
  } catch (error) {
    console.error('[auth] reset email failed', error);
  }

  if (env.allowDevResetLink && emailResult && emailResult.delivered === false) {
    return res.json({ ...generic, devResetUrl: emailResult.resetUrl });
  }
  return res.json(generic);
}));

const resetSchema = z.object({
  token: z.string().min(10).max(200),
  newPassword: z.string().min(1).max(200),
});

authRouter.post('/reset-password', asyncHandler(async (req, res) => {
  const parsed = resetSchema.safeParse(req.body);
  if (!parsed.success) throw new HttpError(400, 'The reset token and a new password are required.');
  const problem = passwordProblem(parsed.data.newPassword);
  if (problem) throw new HttpError(400, problem);

  const userId = await consumePasswordResetToken(parsed.data.token);
  if (!userId) throw new HttpError(400, 'This reset link is invalid or has expired.');

  const hash = await hashPassword(parsed.data.newPassword);
  await query(
    'update users set password_hash = $1, must_change_password = false where id = $2',
    [hash, userId],
  );
  await revokeUserSessions(userId);
  res.json({ ok: true });
}));
