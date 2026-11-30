import { env } from './env.js';

/**
 * Sends a password reset link through Resend when RESEND_API_KEY is set.
 * Without a provider the link is logged server-side (never returned to an
 * unauthenticated client unless ALLOW_DEV_RESET_LINK is explicitly enabled).
 */
export async function sendPasswordResetEmail({ to, username, token }) {
  const url = new URL('/reset', env.appOrigin);
  url.searchParams.set('token', token);

  if (!env.resendApiKey) {
    console.log(`[email] No RESEND_API_KEY set. Reset link for ${username}: ${url.toString()}`);
    return { delivered: false, resetUrl: url.toString() };
  }

  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${env.resendApiKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from: env.mailFrom,
      to: [to],
      subject: 'Reset your E-Vouchers password',
      text: `Hello ${username},\n\nUse this link within 30 minutes to choose a new password:\n${url.toString()}\n\nIf you did not ask for this, you can ignore the email.`,
      html: `<p>Hello ${escapeHtml(username)},</p>
<p>Use the link below within <strong>30 minutes</strong> to choose a new password.</p>
<p><a href="${url.toString()}">Reset my password</a></p>
<p>If you did not ask for this, you can ignore this email.</p>`,
    }),
  });

  if (!response.ok) {
    const detail = await response.text().catch(() => '');
    console.error('[email] Resend rejected the message', response.status, detail);
    throw new Error('Could not send the reset email.');
  }
  return { delivered: true };
}

function escapeHtml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}
