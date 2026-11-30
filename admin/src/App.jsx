import { useEffect, useState } from 'react';
import { Navigate, Outlet, Route, Routes, useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from './auth';
import Brand from './components/Brand';
import Icon from './components/Icon';
import Spinner from './components/Spinner';
import Layout from './components/Layout';
import Login from './pages/Login';
import ForgotPassword from './pages/ForgotPassword';
import ResetPassword from './pages/ResetPassword';
import ChangePassword from './pages/ChangePassword';
import Dashboard from './pages/Dashboard';
import UsersPage from './pages/Users';
import ReportsPage from './pages/Reports';

function SessionSplash({ label = 'Checking your session…' }) {
  return (
    <div className="boot-screen">
      <Brand linked={false} />
      <div className="boot-card">
        <Spinner label={label} />
        <p>{label}</p>
      </div>
    </div>
  );
}

function BootError() {
  const { bootError, reload } = useAuth();
  return (
    <div className="auth-page">
      <main className="auth-wrap">
        <div className="auth-brand">
          <Brand linked={false} />
        </div>
        <div className="auth-card">
          <div className="status-icon status-icon-error" aria-hidden="true">
            <Icon name="alert" size={24} />
          </div>
          <h1 className="auth-title">Cannot reach the console</h1>
          <p className="auth-sub">
            {bootError || 'The server did not respond. Check your connection and try again.'}
          </p>
          <div className="auth-actions">
            <button type="button" className="btn btn-primary block" onClick={reload}>
              <Icon name="refresh" size={17} />
              Try again
            </button>
            <button
              type="button"
              className="btn btn-secondary block"
              onClick={() => window.location.reload()}
            >
              Reload console
            </button>
          </div>
        </div>
      </main>
    </div>
  );
}

function AccessDenied() {
  const { user, signOut } = useAuth();
  const navigate = useNavigate();
  const [busy, setBusy] = useState(false);

  async function handleSignOut() {
    setBusy(true);
    await signOut();
    navigate('/login', { replace: true });
  }

  return (
    <div className="auth-page">
      <main className="auth-wrap">
        <div className="auth-brand">
          <Brand linked={false} />
        </div>
        <div className="auth-card">
          <div className="status-icon status-icon-lock" aria-hidden="true">
            <Icon name="shield" size={25} />
          </div>
          <h1 className="auth-title">Administrator access required</h1>
          <p className="auth-sub">
            You are signed in as <strong>{user?.username}</strong>
            {user?.role ? ` (${user.role})` : ''}. This console is restricted to
            administrator accounts.
          </p>
          <div className="auth-actions">
            <button
              type="button"
              className="btn btn-primary block"
              onClick={handleSignOut}
              disabled={busy}
            >
              <Icon name="logout" size={17} />
              {busy ? 'Signing out…' : 'Sign out'}
            </button>
          </div>
          <p className="auth-footnote">This console is for administrators only.</p>
        </div>
      </main>
    </div>
  );
}

function GuestOnly({ children }) {
  const { user, booting, bootError } = useAuth();
  if (booting) return <SessionSplash />;
  if (bootError) return <BootError />;
  if (user) {
    return <Navigate to={user.mustChangePassword ? '/change-password' : '/'} replace />;
  }
  return children;
}

function RequireAuth() {
  const { user, booting, bootError } = useAuth();
  const location = useLocation();

  if (booting) return <SessionSplash />;
  if (bootError) return <BootError />;
  if (!user) {
    return (
      <Navigate
        to="/login"
        replace
        state={{ from: `${location.pathname}${location.search}` }}
      />
    );
  }
  if (user.mustChangePassword) {
    return <Navigate to="/change-password" replace />;
  }
  if (user.role !== 'admin') return <AccessDenied />;
  return <Outlet />;
}

function RequireUser() {
  const { user, booting, bootError } = useAuth();
  const location = useLocation();

  if (booting) return <SessionSplash />;
  if (bootError) return <BootError />;
  if (!user) {
    return (
      <Navigate
        to="/login"
        replace
        state={{ from: `${location.pathname}${location.search}` }}
      />
    );
  }
  return <Outlet />;
}

function ScrollToTop() {
  const { pathname } = useLocation();
  useEffect(() => {
    window.scrollTo({ top: 0, left: 0, behavior: 'auto' });
  }, [pathname]);
  return null;
}

export default function App() {
  return (
    <>
      <ScrollToTop />
      <Routes>
        <Route
          path="/login"
          element={
            <GuestOnly>
              <Login />
            </GuestOnly>
          }
        />
        <Route path="/forgot" element={<ForgotPassword />} />
        <Route path="/reset" element={<ResetPassword />} />

        <Route element={<RequireUser />}>
          <Route path="/change-password" element={<ChangePassword />} />
        </Route>

        <Route element={<RequireAuth />}>
          <Route element={<Layout />}>
            <Route path="/" element={<Dashboard />} />
            <Route path="/users" element={<UsersPage />} />
            <Route path="/reports" element={<ReportsPage />} />
          </Route>
        </Route>

        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </>
  );
}
