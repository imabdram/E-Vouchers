import { useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { api } from '../api';
import Alert from '../components/Alert';
import AuthShell from '../components/AuthShell';
import { PasswordField } from '../components/Field';
import Icon from '../components/Icon';
import Spinner from '../components/Spinner';
import { passwordProblem } from '../format';

export default function ResetPassword() {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const token = (searchParams.get('token') || '').trim();
  const [newPassword, setNewPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');

    const problem = passwordProblem(newPassword);
    if (problem) {
      setError(problem);
      return;
    }
    if (newPassword !== confirm) {
      setError('The two passwords do not match.');
      return;
    }

    setBusy(true);
    try {
      await api.resetPassword(token, newPassword);
      navigate('/login', {
        replace: true,
        state: {
          message:
            'Your password has been reset. Sign in with your new password.',
        },
      });
    } catch (requestError) {
      setError(requestError?.message || 'Could not reset your password.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthShell>
      <div className="auth-card">
        <Link className="back-link" to="/login">
          <Icon name="arrowLeft" size={16} />
          Back to sign in
        </Link>

        <div className="auth-heading">
          <span className="auth-kicker">Account recovery</span>
          <h1 className="auth-title">Choose a new password</h1>
          <p className="auth-sub">
            Use at least 8 characters, including a letter and a number.
          </p>
        </div>

        {!token ? (
          <>
            <Alert kind="error" className="auth-alert">
              This reset link is missing its token. It may have been copied
              incompletely.
            </Alert>
            <div className="auth-actions">
              <Link className="btn btn-primary block" to="/forgot">
                Request a new link
              </Link>
              <Link className="btn btn-ghost block" to="/login">
                Return to sign in
              </Link>
            </div>
          </>
        ) : (
          <>
            {error ? (
              <Alert kind="error" className="auth-alert">
                {error}
                <span className="alert-inline-link">
                  <Link className="text-link" to="/forgot">
                    Request a new link
                  </Link>
                </span>
              </Alert>
            ) : null}

            <form className="auth-form" onSubmit={handleSubmit} noValidate>
              <PasswordField
                id="reset-new-password"
                label="New password"
                value={newPassword}
                onChange={setNewPassword}
                autoComplete="new-password"
                placeholder="Enter a new password"
                hint="At least 8 characters, with a letter and a number."
                required
                disabled={busy}
                autoFocus
              />
              <PasswordField
                id="reset-confirm-password"
                label="Confirm new password"
                value={confirm}
                onChange={setConfirm}
                autoComplete="new-password"
                placeholder="Repeat the new password"
                required
                disabled={busy}
              />

              <button
                type="submit"
                className="btn btn-primary btn-lg block"
                disabled={busy}
              >
                {busy ? <Spinner size="sm" label="Saving" /> : <Icon name="key" size={17} />}
                {busy ? 'Saving…' : 'Set new password'}
              </button>
            </form>
          </>
        )}
      </div>
    </AuthShell>
  );
}
