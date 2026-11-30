import { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { api } from '../api';
import { useAuth } from '../auth';
import Alert from '../components/Alert';
import AuthShell from '../components/AuthShell';
import { PasswordField } from '../components/Field';
import Icon from '../components/Icon';
import Spinner from '../components/Spinner';
import { passwordProblem } from '../format';

export default function ChangePassword() {
  const { user, refreshUser, signOut } = useAuth();
  const navigate = useNavigate();
  const forced = Boolean(user?.mustChangePassword);
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');

    if (!currentPassword) {
      setError('Enter your current password.');
      return;
    }
    const problem = passwordProblem(newPassword);
    if (problem) {
      setError(problem);
      return;
    }
    if (newPassword !== confirm) {
      setError('The two new passwords do not match.');
      return;
    }
    if (newPassword === currentPassword) {
      setError('Choose a password that is different from your current password.');
      return;
    }

    setBusy(true);
    try {
      await api.changePassword(currentPassword, newPassword);
      try {
        await refreshUser();
      } catch {
        await signOut();
        navigate('/login', {
          replace: true,
          state: {
            message: 'Your password was changed. Sign in again with the new password.',
          },
        });
        return;
      }
      navigate('/', {
        replace: true,
        state: { notice: 'Your password has been updated.' },
      });
    } catch (requestError) {
      setError(requestError?.message || 'Could not change your password.');
    } finally {
      setBusy(false);
    }
  }

  async function handleSignOut() {
    await signOut();
    navigate('/login', { replace: true });
  }

  return (
    <AuthShell>
      <div className="auth-card">
        {!forced ? (
          <Link className="back-link" to="/">
            <Icon name="arrowLeft" size={16} />
            Back to dashboard
          </Link>
        ) : null}

        <div className="auth-heading">
          <span className="auth-kicker">
            {forced ? 'Action required' : 'Account security'}
          </span>
          <h1 className="auth-title">
            {forced ? 'Set a new password' : 'Change password'}
          </h1>
          <p className="auth-sub">
            {forced
              ? 'Your account is using a temporary password. Choose a new one to continue to the console.'
              : 'Choose a strong password you do not use anywhere else.'}
          </p>
        </div>

        {forced ? (
          <Alert kind="info" className="auth-alert">
            Signed in as <strong>{user?.username}</strong>. This step is required
            before you can open the dashboard.
          </Alert>
        ) : null}

        {error ? (
          <Alert kind="error" className="auth-alert">
            {error}
          </Alert>
        ) : null}

        <form className="auth-form" onSubmit={handleSubmit} noValidate>
          <PasswordField
            id="change-current-password"
            label="Current password"
            value={currentPassword}
            onChange={setCurrentPassword}
            autoComplete="current-password"
            placeholder={forced ? 'Enter the temporary password' : 'Enter your current password'}
            required
            disabled={busy}
            autoFocus
          />
          <PasswordField
            id="change-new-password"
            label="New password"
            value={newPassword}
            onChange={setNewPassword}
            autoComplete="new-password"
            placeholder="Enter a new password"
            hint="At least 8 characters, with a letter and a number."
            required
            disabled={busy}
          />
          <PasswordField
            id="change-confirm-password"
            label="Confirm new password"
            value={confirm}
            onChange={setConfirm}
            autoComplete="new-password"
            placeholder="Repeat the new password"
            required
            disabled={busy}
          />

          <button type="submit" className="btn btn-primary btn-lg block" disabled={busy}>
            {busy ? <Spinner size="sm" label="Saving" /> : <Icon name="lock" size={17} />}
            {busy ? 'Updating password…' : 'Update password'}
          </button>
        </form>

        <div className="auth-bottom-row">
          <span>Signed in as {user?.username}</span>
          <button type="button" className="text-button" onClick={handleSignOut}>
            Sign out
          </button>
        </div>
      </div>
    </AuthShell>
  );
}
