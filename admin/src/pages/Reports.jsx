import { useEffect, useMemo, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { api } from '../api';
import Alert from '../components/Alert';
import BarChart from '../components/BarChart';
import Card, { StatCard } from '../components/Card';
import DateRange from '../components/DateRange';
import { Field } from '../components/Field';
import Icon from '../components/Icon';
import PageHeader from '../components/PageHeader';
import Spinner from '../components/Spinner';
import Table from '../components/Table';
import {
  buildBuckets,
  downloadCsv,
  formatBucketFull,
  formatDateTime,
  formatDayLabel,
  formatMoney,
  formatNumber,
  formatRange,
  initials,
  isAbortError,
  isDateOnly,
  kindLabel,
  sourceLabel,
} from '../format';

const GRANULARITIES = [
  { value: 'day', label: 'Day' },
  { value: 'week', label: 'Week' },
  { value: 'month', label: 'Month' },
];

const KINDS = [
  { value: 'all', label: 'All' },
  { value: 'evoucher', label: 'E-voucher' },
  { value: 'sale', label: 'Sales' },
];

function readInitialRange(params) {
  const from = params.get('from');
  const to = params.get('to');
  const preset = params.get('range');
  if (isDateOnly(from) && isDateOnly(to)) {
    return { preset: 'custom', from, to };
  }
  if (['today', 'week', 'month'].includes(preset)) {
    return { preset, from: '', to: '' };
  }
  return { preset: 'month', from: '', to: '' };
}

function KindChip({ kind }) {
  const isSale = kind === 'sale';
  return (
    <span className={`chip ${isSale ? 'chip-slate' : 'chip-red'}`}>
      <span className="chip-dot" aria-hidden="true" />
      {kindLabel(kind)}
    </span>
  );
}

function Segmented({ label, value, options, onChange }) {
  return (
    <div className="segmented segmented-sm" role="group" aria-label={label}>
      {options.map((option) => (
        <button
          key={option.value}
          type="button"
          className={`segment ${value === option.value ? 'is-active' : ''}`.trim()}
          aria-pressed={value === option.value}
          onClick={() => onChange(option.value)}
        >
          {option.label}
        </button>
      ))}
    </div>
  );
}

export default function Reports() {
  const [searchParams] = useSearchParams();
  const initialUserId = searchParams.get('userId') || '';
  const initialKindRaw = searchParams.get('kind') || 'all';
  const initialKind = ['evoucher', 'sale'].includes(initialKindRaw) ? initialKindRaw : 'all';
  const initialGranularityRaw = searchParams.get('granularity') || 'day';
  const initialGranularity = ['day', 'week', 'month'].includes(initialGranularityRaw)
    ? initialGranularityRaw
    : 'day';

  const [range, setRange] = useState(() => readInitialRange(searchParams));
  const [userId, setUserId] = useState(initialUserId);
  const [kind, setKind] = useState(initialKind);
  const [granularity, setGranularity] = useState(initialGranularity);
  const [report, setReport] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [reloadKey, setReloadKey] = useState(0);
  const [flash, setFlash] = useState('');
  const [users, setUsers] = useState([]);
  const [usersLoading, setUsersLoading] = useState(true);
  const [usersError, setUsersError] = useState('');
  const [userDetail, setUserDetail] = useState(null);
  const [userDetailError, setUserDetailError] = useState('');

  useEffect(() => {
    const controller = new AbortController();
    setUsersLoading(true);
    setUsersError('');
    api
      .users({ range: { preset: 'month' } }, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) setUsers(data?.users || []);
      })
      .catch((requestError) => {
        if (!controller.signal.aborted && !isAbortError(requestError)) {
          setUsersError(requestError?.message || 'Could not load the user list.');
        }
      })
      .finally(() => {
        if (!controller.signal.aborted) setUsersLoading(false);
      });
    return () => controller.abort();
  }, []);

  useEffect(() => {
    if (!userId) {
      setUserDetail(null);
      setUserDetailError('');
      return undefined;
    }
    const controller = new AbortController();
    setUserDetail(null);
    setUserDetailError('');
    api
      .user(userId, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) setUserDetail(data);
      })
      .catch((requestError) => {
        if (!controller.signal.aborted && !isAbortError(requestError)) {
          setUserDetail(null);
          setUserDetailError(requestError?.message || 'Could not load this account.');
        }
      });
    return () => controller.abort();
  }, [userId, reloadKey]);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError('');
    setReport(null);

    api
      .reports(
        {
          range,
          userId,
          kind: kind === 'all' ? '' : kind,
          granularity,
        },
        controller.signal,
      )
      .then((data) => {
        if (!controller.signal.aborted) setReport(data);
      })
      .catch((requestError) => {
        if (!controller.signal.aborted && !isAbortError(requestError)) {
          setError(requestError?.message || 'Could not load the report.');
        }
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false);
      });

    return () => controller.abort();
  }, [range, userId, kind, granularity, reloadKey]);

  const selectedUser =
    userDetail?.user || users.find((user) => user.id === userId) || null;

  const activeGranularity = report?.filters?.granularity || granularity;
  const activeKind = report?.filters?.kind || (kind === 'all' ? null : kind);

  const chartData = useMemo(() => {
    if (!report?.range?.from || !report?.range?.to) return [];
    const buckets = buildBuckets(report.range.from, report.range.to, activeGranularity);
    const series = new Map();
    for (const row of report.series || []) {
      series.set(`${row.bucket}|${row.kind}`, row);
    }

    return buckets.map((bucket) => {
      const evoucher = series.get(`${bucket}|evoucher`);
      const sale = series.get(`${bucket}|sale`);
      return {
        day: bucket,
        label: formatDayLabel(bucket, activeGranularity),
        fullLabel: formatBucketFull(bucket, activeGranularity),
        evoucher: Number(evoucher?.count) || 0,
        sale: Number(sale?.count) || 0,
        evoucherTotal: Number(evoucher?.total) || 0,
        saleTotal: Number(sale?.total) || 0,
      };
    });
  }, [report, activeGranularity]);

  const breakdownRows = chartData.map((row) => ({
    ...row,
    totalCount: row.evoucher + row.sale,
  }));

  const totals = report?.totals || {
    evoucher: { count: 0, total: 0 },
    sale: { count: 0, total: 0 },
  };
  const totalTransactions =
    (Number(totals.evoucher?.count) || 0) + (Number(totals.sale?.count) || 0);
  const rangeLabel = formatRange(report?.range);
  const transactions = report?.transactions || [];

  const userOptions = useMemo(() => {
    if (userId && !users.some((user) => user.id === userId)) {
      return [
        ...users,
        { id: userId, username: selectedUser?.username || 'Selected user' },
      ];
    }
    return users;
  }, [users, userId, selectedUser]);

  function handleExport() {
    if (!transactions.length || !report?.range) return;
    const rows = transactions.map((transaction) => [
      formatDateTime(transaction.occurred_at),
      transaction.username || '',
      kindLabel(transaction.kind),
      Number(transaction.amount || 0).toFixed(2),
      transaction.transaction_ref || '',
      sourceLabel(transaction.source),
      transaction.customer_name || transaction.customer || '',
    ]);
    downloadCsv(
      `evouchers-report-${report.range.from}-to-${report.range.to}.csv`,
      ['Date', 'User', 'Type', 'Amount', 'Transaction ref', 'Source', 'Customer'],
      rows,
    );
    setFlash(`Exported ${formatNumber(rows.length)} transactions to CSV.`);
  }

  const transactionColumns = [
    {
      key: 'occurred_at',
      header: 'Date',
      render: (row) => <span className="cell-nowrap">{formatDateTime(row.occurred_at)}</span>,
    },
    {
      key: 'username',
      header: 'User',
      render: (row) => <span className="user-inline">@{row.username}</span>,
    },
    {
      key: 'kind',
      header: 'Type',
      render: (row) => <KindChip kind={row.kind} />,
    },
    {
      key: 'amount',
      header: 'Amount',
      align: 'right',
      render: (row) => <span className="money-positive">{formatMoney(row.amount)}</span>,
    },
    {
      key: 'transaction_ref',
      header: 'Transaction ref',
      render: (row) => (
        <span className="mono cell-muted" title={row.transaction_ref || undefined}>
          {row.transaction_ref || '—'}
        </span>
      ),
    },
    {
      key: 'source',
      header: 'Source',
      render: (row) => <span className="cell-muted">{sourceLabel(row.source)}</span>,
    },
    {
      key: 'customer',
      header: 'Customer',
      render: (row) => (
        <span className="cell-customer">
          {row.customer_name || row.customer || <span className="cell-muted">—</span>}
        </span>
      ),
    },
  ];

  const breakdownColumns = [
    {
      key: 'bucket',
      header: 'Period',
      render: (row) => <strong className="cell-strong">{row.fullLabel}</strong>,
    },
    {
      key: 'evoucherCount',
      header: 'E-vouchers',
      align: 'right',
      render: (row) => (
        <span className={row.evoucher ? '' : 'cell-muted'}>{formatNumber(row.evoucher)}</span>
      ),
    },
    {
      key: 'evoucherTotal',
      header: 'E-voucher value',
      align: 'right',
      render: (row) => (
        <span className={row.evoucherTotal ? 'money-positive' : 'cell-muted'}>
          {formatMoney(row.evoucherTotal)}
        </span>
      ),
    },
    {
      key: 'saleCount',
      header: 'Sales',
      align: 'right',
      render: (row) => (
        <span className={row.sale ? '' : 'cell-muted'}>{formatNumber(row.sale)}</span>
      ),
    },
    {
      key: 'saleTotal',
      header: 'Sales value',
      align: 'right',
      render: (row) => (
        <span className={row.saleTotal ? 'money-positive' : 'cell-muted'}>
          {formatMoney(row.saleTotal)}
        </span>
      ),
    },
    {
      key: 'totalCount',
      header: 'Transactions',
      align: 'right',
      render: (row) => <strong>{formatNumber(row.totalCount)}</strong>,
    },
  ];

  return (
    <>
      <PageHeader
        title="Reports"
        subtitle="Detailed e-voucher and airtime sales reporting."
        actions={
          <button
            type="button"
            className="btn btn-secondary"
            onClick={handleExport}
            disabled={loading || transactions.length === 0}
            title={transactions.length === 0 ? 'No transactions to export' : 'Export current results'}
          >
            <Icon name="download" size={17} />
            Export CSV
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
              onClick={() => setReloadKey((value) => value + 1)}
            >
              <Icon name="refresh" size={15} />
              Try again
            </button>
          }
        >
          {error}
        </Alert>
      ) : null}

      <Card
        title="Report filters"
        subtitle="Combine users or focus on one operator. Totals are split by category."
        className="filters-card"
      >
        <div className="report-filters">
          <DateRange
            value={range}
            onChange={setRange}
            label="Date range"
            className="filter-range"
          />

          <Field
            label="User"
            htmlFor="report-user"
            hint={usersError || (usersLoading ? 'Loading operator accounts…' : undefined)}
          >
            <div className="select-wrap">
              <select
                id="report-user"
                className="input"
                value={userId}
                onChange={(event) => setUserId(event.target.value)}
              >
                <option value="">All users (combined)</option>
                {userOptions.map((user) => (
                  <option key={user.id} value={user.id}>
                    {user.username}
                  </option>
                ))}
              </select>
              <Icon name="chevronRight" size={15} className="select-chevron" />
            </div>
          </Field>

          <Field label="Group by">
            <Segmented
              label="Group by"
              value={granularity}
              options={GRANULARITIES}
              onChange={setGranularity}
            />
          </Field>

          <Field label="Type">
            <Segmented
              label="Transaction type"
              value={kind}
              options={KINDS}
              onChange={setKind}
            />
          </Field>
        </div>
      </Card>

      {userId ? (
        <div className="report-user-banner">
          <span className="avatar" aria-hidden="true">
            {initials(selectedUser?.username)}
          </span>
          <div className="report-user-copy">
            <strong>@{selectedUser?.username || 'Selected user'}</strong>
            <span>
              {selectedUser?.email || 'No email on file'}
              {selectedUser?.isActive === false ? ' · Inactive' : ''}
            </span>
            {userDetailError ? <small className="text-danger">{userDetailError}</small> : null}
          </div>

          <div className="lifetime-totals">
            <div>
              <small>Lifetime e-vouchers</small>
              <strong>
                {userDetail
                  ? formatMoney(userDetail.totals?.evoucher?.total)
                  : '—'}
              </strong>
              <span>
                {userDetail
                  ? `${formatNumber(userDetail.totals?.evoucher?.count)} vouchers`
                  : userDetailError
                    ? 'Unavailable'
                    : 'Loading…'}
              </span>
            </div>
            <div>
              <small>Lifetime airtime sales</small>
              <strong>
                {userDetail ? formatMoney(userDetail.totals?.sale?.total) : '—'}
              </strong>
              <span>
                {userDetail
                  ? `${formatNumber(userDetail.totals?.sale?.count)} sales`
                  : userDetailError
                    ? 'Unavailable'
                    : 'Loading…'}
              </span>
            </div>
          </div>

          <Link className="btn btn-ghost btn-sm report-user-back" to="/users">
            Back to users
          </Link>
        </div>
      ) : null}

      {loading && !report ? (
        <section className="stat-grid stat-grid-3" aria-label="Loading report summary">
          {Array.from({ length: 3 }).map((_, index) => (
            <StatCard key={index} label="Loading" loading />
          ))}
        </section>
      ) : report ? (
        <section className="stat-grid stat-grid-3" aria-label="Report summary">
          <StatCard
            label="E-voucher received"
            value={formatMoney(totals.evoucher?.total)}
            sub={`${formatNumber(totals.evoucher?.count)} vouchers`}
            icon="ticket"
            tone="red"
            money
          />
          <StatCard
            label="Airtime sales"
            value={formatMoney(totals.sale?.total)}
            sub={`${formatNumber(totals.sale?.count)} sales`}
            icon="phone"
            tone="slate"
            money
          />
          <StatCard
            label="Transactions"
            value={formatNumber(totalTransactions)}
            sub={`${rangeLabel}${activeKind ? ` · ${kindLabel(activeKind)} only` : ''}`}
            icon="reports"
            tone="neutral"
          />
        </section>
      ) : null}

      {loading && !report ? (
        <div className="card content-skeleton">
          <span className="skeleton skeleton-heading" />
          <span className="skeleton skeleton-chart" />
        </div>
      ) : report ? (
        <>
          <Card
            title="Activity breakdown"
            subtitle={`${rangeLabel} · Grouped by ${activeGranularity}`}
            actions={<span className="card-hint">Bars show transaction counts</span>}
            className="chart-card"
            bodyClassName="chart-body"
          >
            <BarChart data={chartData} />
          </Card>

          <Card
            title="Period breakdown"
            subtitle="Counts and values per reporting bucket."
            bodyClassName="flush"
          >
            <Table
              columns={breakdownColumns}
              rows={breakdownRows}
              rowKey={(row) => row.day}
              loading={false}
              emptyTitle="No buckets in this range"
              emptyText="Try a wider date range."
              emptyIcon="calendar"
              ariaLabel="Report breakdown"
            />
          </Card>

          <Card
            title="Transactions"
            subtitle={`${formatNumber(transactions.length)} matching transactions (most recent first, up to 200).`}
            bodyClassName="flush"
            actions={
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                onClick={handleExport}
                disabled={transactions.length === 0}
              >
                <Icon name="download" size={15} />
                Export CSV
              </button>
            }
          >
            <Table
              columns={transactionColumns}
              rows={transactions}
              rowKey="id"
              emptyTitle="No transactions match this report"
              emptyText="Adjust the user, date range or transaction type."
              emptyIcon="ticket"
              className="reports-transactions-table"
              ariaLabel="Report transactions"
            />
          </Card>
        </>
      ) : null}

      {loading ? (
        <p className="refresh-note">
          <Spinner size="sm" label="Loading report" />
          Loading report…
        </p>
      ) : null}
    </>
  );
}
