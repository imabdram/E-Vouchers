import { useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from '../auth';
import Alert from '../components/Alert';
import AuthShell from '../components/AuthShell';
import { Field, PasswordField } from '../components/Field';
import Icon from '../components/Icon';
import Spinner from '../components/Spinner';

export default function Login() {
  const { signIn } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const notice = location.state?.message;

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');
    if (!username.trim() || !password) {
      setError('Enter your username and password.');
      return;
    }

    setBusy(true);
    try {
      const user = await signIn(username.trim(), password);
      const requested = location.state?.from;
      const safeRequested =
        typeof requested === 'string' &&
        requested.startsWith('/') &&
        !requested.startsWith('/login');
      const destination = user?.mustChangePassword
        ? '/change-password'
        : safeRequested
          ? requested
          : '/';
      navigate(destination, { replace: true });
    } catch (requestError) {
      setError(requestError?.message || 'Could not sign in. Try again.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthShell>
      <div className="auth-card">
        <div className="auth-heading">
          <span className="auth-kicker">Administrator console</span>
          <h1 className="auth-title">Welcome back</h1>
          <p className="auth-sub">Sign in to manage vouchers, sales and operators.</p>
        </div>

        {notice ? (
          <Alert kind="success" className="auth-alert">
            {notice}
          </Alert>
        ) : null}

        {error ? (
          <Alert kind="error" className="auth-alert">
            {error}
          </Alert>
        ) : null}

        <form className="auth-form" onSubmit={handleSubmit} noValidate>
          <Field label="Username" htmlFor="login-username" required>
            <input
              id="login-username"
              name="username"
              className="input"
              type="text"
              value={username}
              onChange={(event) => setUsername(event.target.value)}
              autoComplete="username"
              autoCapitalize="none"
              spellCheck="false"
              placeholder="your.username"
              autoFocus
              required
              disabled={busy}
            />
          </Field>

          <PasswordField
            id="login-password"
            label="Password"
            value={password}
            onChange={setPassword}
            autoComplete="current-password"
            placeholder="Enter your password"
            required
            disabled={busy}
          />

          <div className="auth-assist">
            <Link className="text-link" to="/forgot">
              Forgot password?
            </Link>
          </div>

          <button type="submit" className="btn btn-primary btn-lg block" disabled={busy}>
            {busy ? <Spinner size="sm" label="Signing in" /> : <Icon name="lock" size={17} />}
            {busy ? 'Signing in…' : 'Sign in'}
          </button>
        </form>

        <p className="auth-note">
          Accounts are created by an administrator. There is no public sign-up.
        </p>
      </div>
    </AuthShell>
  );
}
