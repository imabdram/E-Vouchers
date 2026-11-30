import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api';
import Alert from '../components/Alert';
import AuthShell from '../components/AuthShell';
import CopyButton from '../components/CopyButton';
import { Field } from '../components/Field';
import Icon from '../components/Icon';
import Spinner from '../components/Spinner';

export default function ForgotPassword() {
  const [email, setEmail] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [result, setResult] = useState(null);

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');
    if (!email.trim()) {
      setError('Enter the email address on your account.');
      return;
    }

    setBusy(true);
    try {
      const data = await api.forgotPassword(email.trim());
      setResult(data);
    } catch (requestError) {
      setError(requestError?.message || 'Could not send the reset email.');
    } finally {
      setBusy(false);
    }
  }

  const devResetUrl =
    import.meta.env.DEV && result?.devResetUrl ? result.devResetUrl : null;

  return (
    <AuthShell>
      <div className="auth-card">
        <Link className="back-link" to="/login">
          <Icon name="arrowLeft" size={16} />
          Back to sign in
        </Link>

        <div className="auth-heading">
          <span className="auth-kicker">Account recovery</span>
          <h1 className="auth-title">Reset your password</h1>
          <p className="auth-sub">
            Enter the email address on your account and we will send a reset link.
          </p>
        </div>

        {error ? (
          <Alert kind="error" className="auth-alert">
            {error}
          </Alert>
        ) : null}

        {result ? (
          <>
            <Alert kind="success" className="auth-alert">
              {result.message ||
                'If that email belongs to an active account, a reset link has been sent.'}
            </Alert>

            {devResetUrl ? (
              <div className="dev-reset">
                <span className="dev-badge">Development only</span>
                <p>
                  Email delivery is not configured, so the API returned the reset link.
                  This never appears in a production build.
                </p>
                <div className="dev-reset-row">
                  <a className="text-link dev-reset-anchor" href={devResetUrl}>
                    Open reset link
                    <Icon name="arrowRight" size={15} />
                  </a>
                  <CopyButton value={devResetUrl} label="Copy link" />
                </div>
              </div>
            ) : null}

            <div className="auth-actions">
              <button
                type="button"
                className="btn btn-secondary block"
                onClick={() => {
                  setResult(null);
                  setError('');
                }}
              >
                Send another email
              </button>
              <Link className="btn btn-ghost block" to="/login">
                Return to sign in
              </Link>
            </div>
          </>
        ) : (
          <form className="auth-form" onSubmit={handleSubmit} noValidate>
            <Field label="Email address" htmlFor="forgot-email" required>
              <input
                id="forgot-email"
                name="email"
                className="input"
                type="email"
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                autoComplete="email"
                placeholder="name@example.com"
                autoFocus
                required
                disabled={busy}
              />
            </Field>

            <button type="submit" className="btn btn-primary btn-lg block" disabled={busy}>
              {busy ? <Spinner size="sm" label="Sending" /> : <Icon name="mail" size={17} />}
              {busy ? 'Sending…' : 'Send reset link'}
            </button>
          </form>
        )}

        <p className="auth-note">
          If your account has no email address, ask your administrator to reset the
          password for you.
        </p>
      </div>
    </AuthShell>
  );
}
