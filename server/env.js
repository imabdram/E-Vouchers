import dotenv from 'dotenv';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');

// .env.local is written by `neon deploy`; .env is the fallback.
dotenv.config({ path: path.join(root, '.env.local') });
dotenv.config({ path: path.join(root, '.env') });

function bool(value, fallback = false) {
  if (value === undefined) return fallback;
  return ['1', 'true', 'yes', 'on'].includes(String(value).toLowerCase());
}

export const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  isProd: process.env.NODE_ENV === 'production',
  port: Number(process.env.PORT || 8787),
  databaseUrl: process.env.DATABASE_URL,
  databaseUrlDirect: process.env.DATABASE_URL_UNPOOLED || process.env.DATABASE_URL,
  appOrigin: process.env.APP_ORIGIN || 'http://localhost:8787',
  appTimezone: process.env.APP_TIMEZONE || 'Africa/Nairobi',
  sessionDays: Number(process.env.SESSION_DAYS || 30),
  cookieSecure: bool(process.env.SESSION_COOKIE_SECURE, false),
  resendApiKey: process.env.RESEND_API_KEY || '',
  mailFrom: process.env.MAIL_FROM || 'E-Vouchers <no-reply@evouchers.local>',
  allowDevResetLink: bool(process.env.ALLOW_DEV_RESET_LINK, !process.env.NODE_ENV || process.env.NODE_ENV !== 'production'),
  realtimeUrl: process.env.NEON_REALTIME_URL || '',
  realtimeSecret: process.env.NEON_REALTIME_SECRET || '',
  databaseName: process.env.NEON_DATABASE_NAME || 'neondb',
  adminUsername: process.env.ADMIN_USERNAME || '',
  adminPassword: process.env.ADMIN_PASSWORD || '',
};

if (!env.databaseUrl) {
  throw new Error('DATABASE_URL is missing. Run `neon deploy` or add it to .env.local.');
}
