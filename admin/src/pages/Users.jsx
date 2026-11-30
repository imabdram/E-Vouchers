import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../api';
import Alert from '../components/Alert';
import Card from '../components/Card';
import CopyButton from '../components/CopyButton';
import { Field, PasswordField } from '../components/Field';
import Icon from '../components/Icon';
import ModalFrame from '../components/Modal';
import PageHeader from '../components/PageHeader';
import Spinner from '../components/Spinner';
import Table from '../components/Table';
import {
  formatDate,
  formatDateTime,
  formatMoney,
  formatNumber,
  initials,
  isAbortError,
  passwordProblem,
} from '../format';

const PERIODS = [
  { value: 'today', label: 'Today' },
  { value: 'week', label: 'This week' },
  { value: 'month', label: 'This month' },
];

const PERIOD_LABELS = Object.fromEntries(PERIODS.map((item) => [item.value, item.label]));

function StatusChip({ active }) {
  return (
    <span className={`chip ${active ? 'chip-green' : 'chip-gray'}`}>
      <span className="chip-dot" aria-hidden="true" />
      {active ? 'Active' : 'Inactive'}
    </span>
  );
}

function MoneyCell({ amount, count }) {
  const value = Number(amount) || 0;
  const transactions = Number(count) || 0;
  return (
    <span className="money-cell">
      <span className={value > 0 ? 'money-positive' : 'cell-muted'}>
        {formatMoney(value)}
      </span>
      <small>{formatNumber(transactions)} txns</small>
    </span>
  );
}

function TempPassword({ password }) {
  return (
    <>
      <div className="temp-password">
        <div className="temp-password-head">
          <span>
            <Icon name="key" size={16} />
            Temporary password
          </span>
          <CopyButton value={password} />
        </div>
        <code>{password}</code>
      </div>
      <Alert kind="warning" className="modal-alert">
        Copy this now — it will not be shown again.
      </Alert>
    </>
  );
}

function CreateUserModal({ onClose, onSaved }) {
  const [username, setUsername] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [created, setCreated] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const formId = 'create-user-form';

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');

    const cleanUsername = username.trim();
    if (!/^[A-Za-z0-9._-]{3,32}$/.test(cleanUsername)) {
      setError('Use 3–32 letters, numbers, dots, dashes or underscores.');
      return;
    }
    if (password) {
      const problem = passwordProblem(password);
      if (problem) {
        setError(problem);
        return;
      }
    }

    setBusy(true);
    try {
      const data = await api.createUser({
        username: cleanUsername,
        email: email.trim() || undefined,
        password: password || undefined,
      });
      setCreated(data);
    } catch (requestError) {
      setError(requestError?.message || 'Could not create the user.');
    } finally {
      setBusy(false);
    }
  }

  function finish() {
    onSaved('User created. Share the temporary password securely.');
  }

  return (
    <ModalFrame
      title={created ? 'User created' : 'Create user'}
      subtitle={
        created
          ? `@${created.user?.username || username} can now sign in with the temporary password.`
          : 'Accounts are created here; there is no public sign-up.'
      }
      onClose={created ? finish : onClose}
      closeDisabled={busy}
      footer={
        created ? (
          <button type="button" className="btn btn-primary" onClick={finish}>
            Done
          </button>
        ) : (
          <>
            <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
              Cancel
            </button>
            <button type="submit" form={formId} className="btn btn-primary" disabled={busy}>
              {busy ? <Spinner size="sm" label="Creating" /> : <Icon name="plus" size={16} />}
              {busy ? 'Creating…' : 'Create user'}
            </button>
          </>
        )
      }
    >
      {created ? (
        <>
          <TempPassword password={created.tempPassword} />
          <p className="modal-note">
            <strong>@{created.user?.username || username}</strong> must change this
            password the first time they sign in.
          </p>
        </>
      ) : (
        <form id={formId} className="modal-form" onSubmit={handleSubmit} noValidate>
          {error ? <Alert kind="error">{error}</Alert> : null}

          <Field
            label="Username"
            htmlFor="create-username"
            hint="3–32 letters, numbers, dots, dashes or underscores."
            required
          >
            <input
              id="create-username"
              className="input"
              type="text"
              value={username}
              onChange={(event) => setUsername(event.target.value)}
              autoComplete="off"
              autoCapitalize="none"
              spellCheck="false"
              placeholder="e.g. jane.doe"
              autoFocus
              required
              disabled={busy}
            />
          </Field>

          <Field label="Email (optional)" htmlFor="create-email" hint="Used for password reset links.">
            <input
              id="create-email"
              className="input"
              type="email"
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              autoComplete="email"
              placeholder="name@example.com"
              disabled={busy}
            />
          </Field>

          <PasswordField
            id="create-password"
            label="Initial password (optional)"
            value={password}
            onChange={setPassword}
            autoComplete="new-password"
            placeholder="Leave blank to generate one"
            hint="Leave blank to generate a secure temporary password."
            disabled={busy}
          />
        </form>
      )}
    </ModalFrame>
  );
}

function EditEmailModal({ user, onClose, onSaved }) {
  const [email, setEmail] = useState(user.email || '');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');
    setBusy(true);
    try {
      await api.updateUser(user.id, { email: email.trim() || null });
      onSaved(`Email updated for @${user.username}.`);
    } catch (requestError) {
      setError(requestError?.message || 'Could not update the email.');
      setBusy(false);
    }
  }

  return (
    <ModalFrame
      title={`Edit @${user.username}`}
      subtitle="Update the address used for password reset links."
      onClose={onClose}
      closeDisabled={busy}
      footer={
        <>
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button type="submit" form="edit-email-form" className="btn btn-primary" disabled={busy}>
            {busy ? <Spinner size="sm" label="Saving" /> : <Icon name="check" size={16} />}
            {busy ? 'Saving…' : 'Save email'}
          </button>
        </>
      }
    >
      <form id="edit-email-form" className="modal-form" onSubmit={handleSubmit}>
        {error ? <Alert kind="error">{error}</Alert> : null}
        <Field
          label="Email address"
          htmlFor="edit-email"
          hint="Leave blank to remove the email. Password reset emails will then be unavailable."
        >
          <input
            id="edit-email"
            className="input"
            type="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            autoComplete="email"
            placeholder="name@example.com"
            autoFocus
            disabled={busy}
          />
        </Field>
      </form>
    </ModalFrame>
  );
}

function ResetPasswordModal({ user, onClose, onSaved }) {
  const [result, setResult] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function handleReset() {
    setError('');
    setBusy(true);
    try {
      const data = await api.resetUserPassword(user.id);
      setResult(data);
    } catch (requestError) {
      setError(requestError?.message || 'Could not reset the password.');
    } finally {
      setBusy(false);
    }
  }

  function finish() {
    onSaved(`Password reset for @${user.username}.`);
  }

  return (
    <ModalFrame
      title={result ? 'Password reset' : 'Reset password'}
      subtitle={`A new temporary password will be created for @${user.username}.`}
      onClose={result ? finish : onClose}
      closeDisabled={busy}
      footer={
        result ? (
          <button type="button" className="btn btn-primary" onClick={finish}>
            Done
          </button>
        ) : (
          <>
            <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
              Cancel
            </button>
            <button type="button" className="btn btn-primary" onClick={handleReset} disabled={busy}>
              {busy ? <Spinner size="sm" label="Resetting" /> : <Icon name="key" size={16} />}
              {busy ? 'Resetting…' : 'Reset password'}
            </button>
          </>
        )
      }
    >
      {error ? <Alert kind="error">{error}</Alert> : null}
      {result ? (
        <>
          <TempPassword password={result.tempPassword} />
          <p className="modal-note">
            This user has been signed out everywhere. They must use the temporary
            password on their next sign-in and choose a new one.
          </p>
        </>
      ) : (
        <Alert kind="warning">
          This immediately signs <strong>@{user.username}</strong> out of every
          device and replaces their current password. They will be required to
          choose a new password when they sign in.
        </Alert>
      )}
    </ModalFrame>
  );
}

function ToggleStatusModal({ user, onClose, onSaved }) {
  const nextActive = !user.isActive;
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function handleConfirm() {
    setError('');
    setBusy(true);
    try {
      await api.updateUser(user.id, { isActive: nextActive });
      onSaved(`@${user.username} is now ${nextActive ? 'active' : 'inactive'}.`);
    } catch (requestError) {
      setError(requestError?.message || 'Could not update the account.');
      setBusy(false);
    }
  }

  return (
    <ModalFrame
      title={`${nextActive ? 'Activate' : 'Deactivate'} @${user.username}`}
      subtitle={
        nextActive
          ? 'The account will be able to sign in and sync again.'
          : 'The account will be blocked and signed out everywhere.'
      }
      onClose={onClose}
      closeDisabled={busy}
      footer={
        <>
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button type="button" className="btn btn-primary" onClick={handleConfirm} disabled={busy}>
            {busy ? <Spinner size="sm" label="Saving" /> : <Icon name="check" size={16} />}
            {busy ? 'Saving…' : nextActive ? 'Activate user' : 'Deactivate user'}
          </button>
        </>
      }
    >
      {error ? <Alert kind="error">{error}</Alert> : null}
      <Alert kind={nextActive ? 'info' : 'warning'}>
        {nextActive
          ? 'Existing transactions are kept and the user can resume syncing immediately.'
          : 'Their existing vouchers and sales are kept. New sign-ins and sync requests will be rejected until the account is reactivated.'}
      </Alert>
    </ModalFrame>
  );
}

export default function Users() {
  const [period, setPeriod] = useState({ preset: 'month', from: '', to: '' });
  const [search, setSearch] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');
  const [status, setStatus] = useState('');
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [flash, setFlash] = useState('');
  const [refreshKey, setRefreshKey] = useState(0);
  const [modal, setModal] = useState(null);

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(search.trim()), 300);
    return () => clearTimeout(timer);
  }, [search]);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError('');

    api
      .users({ search: debouncedSearch, status, range: period }, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) setUsers(data?.users || []);
      })
      .catch((requestError) => {
        if (!controller.signal.aborted && !isAbortError(requestError)) {
          setError(requestError?.message || 'Could not load users.');
        }
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false);
      });

    return () => controller.abort();
  }, [debouncedSearch, status, period, refreshKey]);

  function handleSaved(message) {
    setModal(null);
    setFlash(message);
    setRefreshKey((value) => value + 1);
  }

  const columns = [
    {
      key: 'username',
      header: 'Username',
      render: (user) => (
        <div className="user-cell">
          <span className="avatar avatar-sm" aria-hidden="true">
            {initials(user.username)}
          </span>
          <span className="user-cell-text">
            <strong>@{user.username}</strong>
            {user.mustChangePassword ? (
              <small>Password reset pending</small>
            ) : null}
          </span>
        </div>
      ),
    },
    {
      key: 'email',
      header: 'Email',
      render: (user) => (
        <span className={user.email ? '' : 'cell-muted'}>{user.email || '—'}</span>
      ),
    },
    {
      key: 'isActive',
      header: 'Status',
      render: (user) => <StatusChip active={Boolean(user.isActive)} />,
    },
    {
      key: 'createdAt',
      header: 'Registered',
      render: (user) => <span className="cell-nowrap">{formatDate(user.createdAt)}</span>,
    },
    {
      key: 'lastLoginAt',
      header: 'Last login',
      render: (user) =>
        user.lastLoginAt ? (
          <span className="cell-nowrap">{formatDateTime(user.lastLoginAt)}</span>
        ) : (
          <span className="cell-muted">Never</span>
        ),
    },
    {
      key: 'evoucherTotal',
      header: 'E-voucher total',
      align: 'right',
      render: (user) => <MoneyCell amount={user.evoucherTotal} count={user.evoucherCount} />,
    },
    {
      key: 'saleTotal',
      header: 'Sales total',
      align: 'right',
      render: (user) => <MoneyCell amount={user.saleTotal} count={user.saleCount} />,
    },
    {
      key: 'actions',
      header: 'Actions',
      className: 'actions-cell',
      headerClassName: 'actions-cell',
      render: (user) => (
        <div className="row-actions">
          <Link className="btn btn-ghost btn-xs" to={`/reports?userId=${encodeURIComponent(user.id)}`}>
            Report
          </Link>
          <button
            type="button"
            className="btn btn-ghost btn-xs"
            onClick={() => setModal({ type: 'edit', user })}
          >
            Edit
          </button>
          <button
            type="button"
            className="btn btn-ghost btn-xs"
            onClick={() => setModal({ type: 'reset', user })}
          >
            Reset password
          </button>
          <button
            type="button"
            className={`btn btn-ghost btn-xs ${user.isActive ? 'text-danger' : 'text-green'}`}
            onClick={() => setModal({ type: 'toggle', user })}
          >
            {user.isActive ? 'Deactivate' : 'Activate'}
          </button>
        </div>
      ),
    },
  ];

  return (
    <>
      <PageHeader
        title="Users"
        subtitle={`Manage operator accounts · Activity ${PERIOD_LABELS[period.preset] || 'this month'}`}
        actions={
          <button type="button" className="btn btn-primary" onClick={() => setModal({ type: 'create' })}>
            <Icon name="plus" size={17} />
            Create user
          </button>
        }
      />

      {flash ? (
        <Alert kind="success" onDismiss={() => setFlash('')}>
          {flash}
        </Alert>
      ) : null}

      {error ? (
        <Alert
          kind="error"
          onDismiss={() => setError('')}
          action={
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() => setRefreshKey((value) => value + 1)}
            >
              <Icon name="refresh" size={15} />
              Try again
            </button>
          }
        >
          {error}
        </Alert>
      ) : null}

      <div className="toolbar users-toolbar">
        <div className="search-field">
          <Icon name="search" size={18} />
          <input
            className="search-input"
            type="search"
            value={search}
            onChange={(event) => setSearch(event.target.value)}
            placeholder="Search username or email"
            aria-label="Search users"
          />
          {search ? (
            <button
              type="button"
              className="search-clear"
              onClick={() => setSearch('')}
              aria-label="Clear search"
            >
              <Icon name="close" size={15} />
            </button>
          ) : null}
        </div>

        <label className="compact-select">
          <span className="sr-only">Account status</span>
          <select
            value={status}
            onChange={(event) => setStatus(event.target.value)}
            aria-label="Filter by account status"
          >
            <option value="">All statuses</option>
            <option value="active">Active</option>
            <option value="inactive">Inactive</option>
          </select>
          <Icon name="chevronRight" size={14} className="select-chevron" />
        </label>

        <label className="compact-select">
          <span className="sr-only">Activity period</span>
          <select
            value={period.preset}
            onChange={(event) =>
              setPeriod({ preset: event.target.value, from: '', to: '' })
            }
            aria-label="Totals activity period"
          >
            {PERIODS.map((item) => (
              <option key={item.value} value={item.value}>
                {item.label}
              </option>
            ))}
          </select>
          <Icon name="chevronRight" size={14} className="select-chevron" />
        </label>

        <span className="toolbar-meta">
          {loading ? 'Loading users…' : `${formatNumber(users.length)} user${users.length === 1 ? '' : 's'}`}
        </span>
      </div>

      <Card bodyClassName="flush">
        <Table
          columns={columns}
          rows={users}
          rowKey="id"
          loading={loading}
          loadingRows={6}
          emptyTitle={
            error
              ? 'Could not load users'
              : debouncedSearch || status
                ? 'No users match your filters'
                : 'No users yet'
          }
          emptyText={
            error
              ? 'Use Try again above, then refresh the list.'
              : debouncedSearch || status
                ? 'Try a different search term or status.'
                : 'Create the first operator account to get started.'
          }
          emptyIcon="users"
          className="users-table"
          emptyAction={
            !error && !debouncedSearch && !status ? (
              <button type="button" className="btn btn-primary btn-sm" onClick={() => setModal({ type: 'create' })}>
                <Icon name="plus" size={15} />
                Create user
              </button>
            ) : null
          }
          ariaLabel="Operator accounts"
        />
      </Card>

      {modal?.type === 'create' ? (
        <CreateUserModal onClose={() => setModal(null)} onSaved={handleSaved} />
      ) : null}
      {modal?.type === 'edit' ? (
        <EditEmailModal user={modal.user} onClose={() => setModal(null)} onSaved={handleSaved} />
      ) : null}
      {modal?.type === 'reset' ? (
        <ResetPasswordModal user={modal.user} onClose={() => setModal(null)} onSaved={handleSaved} />
      ) : null}
      {modal?.type === 'toggle' ? (
        <ToggleStatusModal user={modal.user} onClose={() => setModal(null)} onSaved={handleSaved} />
      ) : null}
    </>
  );
}
