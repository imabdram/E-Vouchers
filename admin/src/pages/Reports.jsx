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
  formatDate,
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
  todayISO,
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

const RANKING_LIMITS = [
  { value: 5, label: 'Top 5' },
  { value: 10, label: 'Top 10' },
  { value: 25, label: 'Top 25' },
];

const ROW_LIMITS = [
  { value: 200, label: '200 rows' },
  { value: 500, label: '500 rows' },
  { value: 1000, label: '1000 rows' },
  { value: 2000, label: '2000 rows' },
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

/** Ranking block: top payers and the most frequent customers side by side. */
function CustomerRanking({ customers, limit, onLimit, onSearch }) {
  const rows = useMemo(() => {
    const alive = (customers || []).filter((row) => row.key && row.key !== 'unknown');
    return {
      payers: [...alive].sort((a, b) => b.total - a.total).slice(0, limit),
      frequent: [...alive].sort((a, b) => b.count - a.count).slice(0, limit),
    };
  }, [customers, limit]);

  const empty = rows.payers.length === 0;

  return (
    <Card
      title="Customers"
      subtitle="Ranked from the sale messages in this period."
      actions={
        <Segmented label="How many" value={limit} options={RANKING_LIMITS} onChange={onLimit} />
      }
      bodyClassName="ranking-body"
    >
      {empty ? (
        <div className="empty-state">
          <span className="empty-state-icon" aria-hidden="true">
            <Icon name="users" size={24} />
          </span>
          <strong>No customers in this period</strong>
          <p>Customers appear here once sale messages are recorded.</p>
        </div>
      ) : (
        <div className="ranking-grid">
          <section className="ranking-panel">
            <header className="ranking-head">
              <span className="ranking-title">Top payers</span>
              <span className="card-hint">Highest total</span>
            </header>
            <ol className="ranking-list">
              {rows.payers.map((row, index) => (
                <li key={`payer-${row.key}`}>
                  <button
                    type="button"
                    className="ranking-row"
                    onClick={() => onSearch(row.name || row.number || row.key)}
                  >
                    <span className={`ranking-rank ${index === 0 ? 'is-first' : ''}`}>
                      {index + 1}
                    </span>
                    <span className="avatar avatar-sm" aria-hidden="true">
                      {initials(row.name || row.number || row.key)}
                    </span>
                    <span className="ranking-copy">
                      <strong>{row.name || row.number || 'Unknown customer'}</strong>
                      <small>
                        {formatNumber(row.count)} sale{Number(row.count) === 1 ? '' : 's'}
                        {row.lastAt ? ` · last ${formatDate(row.lastAt)}` : ''}
                      </small>
                    </span>
                    <span className="ranking-amount">{formatMoney(row.total)}</span>
                  </button>
                </li>
              ))}
            </ol>
          </section>

          <section className="ranking-panel">
            <header className="ranking-head">
              <span className="ranking-title">Most frequent</span>
              <span className="card-hint">Most purchases</span>
            </header>
            <ol className="ranking-list">
              {rows.frequent.map((row, index) => (
                <li key={`frequent-${row.key}`}>
                  <button
                    type="button"
                    className="ranking-row"
                    onClick={() => onSearch(row.name || row.number || row.key)}
                  >
                    <span className={`ranking-rank ${index === 0 ? 'is-first' : ''}`}>
                      {index + 1}
                    </span>
                    <span className="avatar avatar-sm" aria-hidden="true">
                      {initials(row.name || row.number || row.key)}
                    </span>
                    <span className="ranking-copy">
                      <strong>{row.name || row.number || 'Unknown customer'}</strong>
                      <small>{formatMoney(row.total)} in total</small>
                    </span>
                    <span className="ranking-count">{formatNumber(row.count)}</span>
                  </button>
                </li>
              ))}
            </ol>
          </section>
        </div>
      )}
    </Card>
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
  const [rowLimit, setRowLimit] = useState(200);
  const [rankLimit, setRankLimit] = useState(5);
  const [search, setSearch] = useState('');
  const [report, setReport] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [reloadKey, setReloadKey] = useState(0);
  const [flash, setFlash] = useState('');
  const [userDetail, setUserDetail] = useState(null);
  const [userDetailError, setUserDetailError] = useState('');
  const [todaySummary, setTodaySummary] = useState(null);

  useEffect(() => {
    const controller = new AbortController();
    api
      .reports({ range: { preset: 'today' } }, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) setTodaySummary(data?.totals || null);
      })
      .catch(() => {
        // A missing "today" figure only hides one chip; it never blocks the page.
      });
    return () => controller.abort();
  }, [reloadKey]);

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
          limit: rowLimit,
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
  }, [range, userId, kind, granularity, rowLimit, reloadKey]);

  const selectedUser = userDetail?.user || null;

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
    totalValue: row.evoucherTotal + row.saleTotal,
  }));

  const totals = report?.totals || {
    evoucher: { count: 0, total: 0 },
    sale: { count: 0, total: 0 },
  };
  const totalTransactions =
    (Number(totals.evoucher?.count) || 0) + (Number(totals.sale?.count) || 0);
  const rangeLabel = formatRange(report?.range);
  const isMonthPreset = range.preset === 'month';

  const customers = report?.customers || [];
  const perUser = report?.perUser || [];

  const allTransactions = report?.transactions || [];
  const query = search.trim().toLowerCase();
  const transactions = useMemo(() => {
    if (!query) return allTransactions;
    return allTransactions.filter((row) =>
      [
        row.customer,
        row.customer_name,
        row.username,
        row.transaction_ref,
        kindLabel(row.kind),
        sourceLabel(row.source),
      ]
        .filter(Boolean)
        .some((value) => String(value).toLowerCase().includes(query)),
    );
  }, [allTransactions, query]);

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

  function handleExportCustomers() {
    if (!customers.length || !report?.range) return;
    const rows = [...customers]
      .sort((a, b) => b.total - a.total)
      .map((row) => [
        row.name || row.number || row.key,
        row.number || '',
        Number(row.count) || 0,
        Number(row.total || 0).toFixed(2),
      ]);
    downloadCsv(
      `evouchers-customers-${report.range.from}-to-${report.range.to}.csv`,
      ['Customer', 'Number', 'Sales', 'Total'],
      rows,
    );
    setFlash(`Exported ${formatNumber(rows.length)} customers to CSV.`);
  }

  const customerColumns = [
    {
      key: 'customer',
      header: 'Customer',
      sortValue: (row) => row.name || row.number || row.key,
      render: (row) => (
        <div className="cust-cell">
          <span className="avatar avatar-sm" aria-hidden="true">
            {initials(row.name || row.number || row.key)}
          </span>
          <div>
            <strong>{row.name || row.number || 'Unknown'}</strong>
            {row.number && row.name ? <small>{row.number}</small> : null}
          </div>
        </div>
      ),
    },
    {
      key: 'count',
      header: 'Sales',
      align: 'right',
      sortValue: (row) => Number(row.count) || 0,
      render: (row) => formatNumber(row.count),
    },
    {
      key: 'total',
      header: 'Total value',
      align: 'right',
      sortValue: (row) => Number(row.total) || 0,
      render: (row) => <span className="money-positive">{formatMoney(row.total)}</span>,
    },
    {
      key: 'average',
      header: 'Average',
      align: 'right',
      sortValue: (row) => (Number(row.count) ? Number(row.total) / Number(row.count) : 0),
      render: (row) =>
        formatMoney(Number(row.count) ? Number(row.total) / Number(row.count) : 0),
    },
    {
      key: 'lastAt',
      header: 'Last sale',
      sortValue: (row) => new Date(row.lastAt || 0).getTime(),
      render: (row) => <span className="cell-muted">{formatDateTime(row.lastAt)}</span>,
    },
  ];

  const operatorColumns = [
    {
      key: 'username',
      header: 'Operator',
      render: (row) => (
        <span className="user-inline">
          @{row.username}
          {row.isActive === false ? <span className="chip chip-gray">Inactive</span> : null}
        </span>
      ),
    },
    {
      key: 'evoucherTotal',
      header: 'E-vouchers',
      align: 'right',
      sortValue: (row) => Number(row.evoucherTotal) || 0,
      render: (row) => (
        <span className={Number(row.evoucherTotal) ? 'money-positive' : 'cell-muted'}>
          {formatMoney(row.evoucherTotal)}
          <small className="cell-count">{formatNumber(row.evoucherCount)}</small>
        </span>
      ),
    },
    {
      key: 'saleTotal',
      header: 'Sales',
      align: 'right',
      sortValue: (row) => Number(row.saleTotal) || 0,
      render: (row) => (
        <span className={Number(row.saleTotal) ? '' : 'cell-muted'}>
          {formatMoney(row.saleTotal)}
          <small className="cell-count">{formatNumber(row.saleCount)}</small>
        </span>
      ),
    },
  ];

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
      sortValue: (row) => Number(row.amount) || 0,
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
      sortValue: (row) => row.evoucher,
      render: (row) => (
        <span className={row.evoucher ? '' : 'cell-muted'}>{formatNumber(row.evoucher)}</span>
      ),
    },
    {
      key: 'evoucherTotal',
      header: 'E-voucher value',
      align: 'right',
      sortValue: (row) => row.evoucherTotal,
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
      sortValue: (row) => row.sale,
      render: (row) => (
        <span className={row.sale ? '' : 'cell-muted'}>{formatNumber(row.sale)}</span>
      ),
    },
    {
      key: 'saleTotal',
      header: 'Sales value',
      align: 'right',
      sortValue: (row) => row.saleTotal,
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
      sortValue: (row) => row.totalCount,
      render: (row) => <strong>{formatNumber(row.totalCount)}</strong>,
    },
  ];

  return (
    <>
      <PageHeader
        title="Reports"
        subtitle={`Today is ${formatDate(todayISO())} · totals in the operator's reporting time zone.`}
        actions={
          <div className="page-actions">
            <button
              type="button"
              className="btn btn-secondary"
              onClick={handleExportCustomers}
              disabled={loading || customers.length === 0}
              title={customers.length === 0 ? 'No customers in this period' : 'Export customers'}
            >
              <Icon name="users" size={17} />
              Customers CSV
            </button>
            <button
              type="button"
              className="btn btn-primary"
              onClick={handleExport}
              disabled={loading || transactions.length === 0}
              title={transactions.length === 0 ? 'No transactions to export' : 'Export current results'}
            >
              <Icon name="download" size={17} />
              Export CSV
            </button>
          </div>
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

      <Card className="filters-card" bodyClassName="filters-body">
        <div className="filter-primary">
          <DateRange value={range} onChange={setRange} label="Date range" />
          <Field label="User" htmlFor="report-user">
            <div className="select-wrap">
              <select
                id="report-user"
                className="input"
                value={userId}
                onChange={(event) => setUserId(event.target.value)}
              >
                <option value="">All users (combined)</option>
                {userId && !selectedUser ? (
                  <option value={userId}>Selected user</option>
                ) : null}
                {selectedUser ? (
                  <option value={selectedUser.id}>{selectedUser.username}</option>
                ) : null}
              </select>
              <Icon name="chevronRight" size={15} className="select-chevron" />
            </div>
          </Field>
        </div>

        <div className="filter-row">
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
          <Field label="Rows in lists">
            <Segmented
              label="Rows in lists"
              value={rowLimit}
              options={ROW_LIMITS}
              onChange={setRowLimit}
            />
          </Field>
          <span className="filter-summary">
            {loading ? (
              <Spinner size="sm" label="Loading" />
            ) : (
              <>
                <strong>{rangeLabel}</strong>
                {activeKind ? ` · ${kindLabel(activeKind)} only` : ''}
              </>
            )}
          </span>
        </div>
      </Card>

      {userId && selectedUser ? (
        <div className="report-user-banner">
          <span className="avatar" aria-hidden="true">
            {initials(selectedUser.username)}
          </span>
          <div className="report-user-copy">
            <strong>@{selectedUser.username}</strong>
            <span>
              {selectedUser.email || 'No email on file'}
              {selectedUser.isActive === false ? ' · Inactive' : ''}
            </span>
            {userDetailError ? <small className="text-danger">{userDetailError}</small> : null}
          </div>

          <div className="lifetime-totals">
            <div>
              <small>Lifetime e-vouchers</small>
              <strong>
                {userDetail ? formatMoney(userDetail.totals?.evoucher?.total) : '—'}
              </strong>
              <span>
                {userDetail
                  ? `${formatNumber(userDetail.totals?.evoucher?.count)} vouchers`
                  : 'Loading…'}
              </span>
            </div>
            <div>
              <small>Lifetime airtime sales</small>
              <strong>{userDetail ? formatMoney(userDetail.totals?.sale?.total) : '—'}</strong>
              <span>
                {userDetail ? `${formatNumber(userDetail.totals?.sale?.count)} sales` : 'Loading…'}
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
            sub={`${formatNumber(totals.evoucher?.count)} vouchers${
              todaySummary && !isMonthPreset
                ? ` · ${formatMoney(todaySummary.evoucher?.total)} today`
                : ''
            }`}
            icon="ticket"
            tone="red"
            money
          />
          <StatCard
            label="Airtime sales"
            value={formatMoney(totals.sale?.total)}
            sub={`${formatNumber(totals.sale?.count)} sales${
              todaySummary && !isMonthPreset
                ? ` · ${formatMoney(todaySummary.sale?.total)} today`
                : ''
            }`}
            icon="phone"
            tone="slate"
            money
          />
          <StatCard
            label="Customers"
            value={formatNumber(customers.filter((row) => row.key !== 'unknown').length)}
            sub={
              customers.length
                ? `top payer ${formatMoney(
                    Math.max(...customers.map((row) => Number(row.total) || 0)),
                  )}`
                : 'no customers yet'
            }
            icon="users"
            tone="green"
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
          <CustomerRanking
            customers={customers}
            limit={rankLimit}
            onLimit={setRankLimit}
            onSearch={(value) => setSearch(value)}
          />

          {!userId && perUser.length ? (
            <Card
              title="Operators"
              subtitle="Who collected the most in this period."
              bodyClassName="flush"
            >
              <Table
                columns={operatorColumns}
                rows={perUser}
                rowKey="id"
                initialSort={{ key: 'saleTotal', direction: 'desc' }}
                emptyTitle="No operators in this period"
                emptyIcon="users"
                ariaLabel="Operator totals"
              />
            </Card>
          ) : null}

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
            subtitle="Counts and values per reporting bucket. Click a column to sort."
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
            title="Customers"
            subtitle="Every customer in this period, most value first."
            bodyClassName="flush"
            actions={
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                onClick={handleExportCustomers}
                disabled={customers.length === 0}
              >
                <Icon name="download" size={15} />
                Export customers
              </button>
            }
          >
            <Table
              columns={customerColumns}
              rows={customers}
              rowKey={(row) => row.key}
              initialSort={{ key: 'total', direction: 'desc' }}
              emptyTitle="No customers in this period"
              emptyText="Customers appear once sale messages are recorded."
              emptyIcon="users"
              ariaLabel="Report customers"
            />
          </Card>

          <Card
            title="Transactions"
            subtitle={`${formatNumber(transactions.length)}${
              query ? ` of ${formatNumber(allTransactions.length)}` : ''
            } shown (most recent first, up to ${formatNumber(rowLimit)}).`}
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
            <div className="table-toolbar">
              <div className="search-field">
                <Icon name="search" size={18} />
                <input
                  className="search-input"
                  type="search"
                  value={search}
                  onChange={(event) => setSearch(event.target.value)}
                  placeholder="Search customer, user, reference…"
                  aria-label="Search transactions"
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
              <span className="toolbar-meta">
                Click a heading to sort · sort again to reverse
              </span>
            </div>
            <Table
              columns={transactionColumns}
              rows={transactions}
              rowKey="id"
              emptyTitle={query ? 'No transactions match the search' : 'No transactions match this report'}
              emptyText="Adjust the user, date range or transaction type."
              emptyIcon="ticket"
              className="reports-transactions-table"
              ariaLabel="Report transactions"
            />
          </Card>
        </>
      ) : null}

      {loading && report ? (
        <p className="refresh-note">
          <Spinner size="sm" label="Loading report" />
          Loading report…
        </p>
      ) : null}
    </>
  );
}
