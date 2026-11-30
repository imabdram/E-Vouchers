import { useState } from 'react';
import { Link, NavLink, Outlet, useNavigate } from 'react-router-dom';
import { useAuth } from '../auth';
import { initials } from '../format';
import Brand from './Brand';
import Icon from './Icon';

const NAV_ITEMS = [
  { to: '/', label: 'Dashboard', icon: 'dashboard', end: true },
  { to: '/users', label: 'Users', icon: 'users', end: false },
  { to: '/reports', label: 'Reports', icon: 'reports', end: false },
];

export default function AppShell() {
  const { user, signOut } = useAuth();
  const navigate = useNavigate();
  const [signingOut, setSigningOut] = useState(false);

  async function handleSignOut() {
    if (signingOut) return;
    setSigningOut(true);
    await signOut();
    navigate('/login', { replace: true });
  }

  const username = user?.username || 'Administrator';

  return (
    <div className="app-shell">
      <aside className="sidebar">
        <Brand />
        <p className="nav-section">Workspace</p>
        <nav className="sidebar-nav" aria-label="Primary navigation">
          {NAV_ITEMS.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              className={({ isActive }) => `nav-link ${isActive ? 'is-active' : ''}`.trim()}
            >
              <Icon name={item.icon} size={19} />
              <span>{item.label}</span>
            </NavLink>
          ))}
        </nav>

        <div className="sidebar-footer">
          <div className="user-card">
            <span className="avatar" aria-hidden="true">{initials(username)}</span>
            <span className="user-card-text">
              <strong>{username}</strong>
              <small>Administrator</small>
            </span>
          </div>
          <Link to="/change-password" className="btn btn-ghost btn-sm signout-button">
            <Icon name="key" size={17} />
            Change password
          </Link>
          <button
            type="button"
            className="btn btn-ghost btn-sm signout-button"
            onClick={handleSignOut}
            disabled={signingOut}
          >
            <Icon name="logout" size={17} />
            {signingOut ? 'Signing out…' : 'Sign out'}
          </button>
        </div>
      </aside>

      <header className="mobile-topbar">
        <Brand subtitle="Admin console" />
        <button
          type="button"
          className="icon-button"
          onClick={handleSignOut}
          disabled={signingOut}
          aria-label="Sign out"
        >
          <Icon name="logout" size={20} />
        </button>
      </header>

      <main className="main">
        <div className="content">
          <Outlet />
        </div>
      </main>

      <nav className="mobile-nav" aria-label="Primary navigation">
        {NAV_ITEMS.map((item) => (
          <NavLink
            key={item.to}
            to={item.to}
            end={item.end}
            className={({ isActive }) => `mobile-nav-link ${isActive ? 'is-active' : ''}`.trim()}
          >
            <Icon name={item.icon} size={21} />
            <span>{item.label}</span>
          </NavLink>
        ))}
      </nav>
    </div>
  );
}
