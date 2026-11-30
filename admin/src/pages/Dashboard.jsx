import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { api } from '../api';
import Alert from '../components/Alert';
import BarChart from '../components/BarChart';
import Card, { StatCard } from '../components/Card';
import DateRange from '../components/DateRange';
import Icon from '../components/Icon';
import PageHeader from '../components/PageHeader';
import Spinner from '../components/Spinner';
import Table from '../components/Table';
import {
  dateRangeDays,
  dayKey,
  formatDate,
  formatDateTime,
  formatDayLabel,
  formatMoney,
  formatNumber,
  formatRange,
  isAbortError,
  kindLabel,
  sourceLabel,
} from '../format';

const LIVE_LABELS = {
  checking: 'Checking updates',
  connecting: 'Connecting…',
  live: 'Live',
  polling: 'Live · polling',
};

const LIVE_TITLES = {
  checking: 'Checking whether realtime updates are configured.',
  connecting: 'Connecting to the realtime service. Polling resumes if it fails.',
  live: 'Dashboard values update in realtime.',
  polling: 'Realtime is unavailable, so the dashboard refreshes every 20 seconds.',
};

function LiveStatus({ status }) {
  return (
    <span
      className={`live-status live-${status}`.trim()}
      title={LIVE_TITLES[status] || LIVE_TITLES.polling}
    >
      <span className="live-dot" aria-hidden="true" />
      {LIVE_LABELS[status] || LIVE_LABELS.polling}
    </span>
  );
}

function kindChip(kind) {
  const isSale = kind === 'sale';
  return (
    <span className={`chip ${isSale ? 'chip-slate' : 'chip-red'}`}>
      <span className="chip-dot" aria-hidden="true" />
      {kindLabel(kind)}
    </span>
  );
}

const RECENT_COLUMNS = [
  {
    key: 'occurred_at',
    header: 'Date',
    render: (row) => (
      <span className="cell-nowrap">{formatDateTime(row.occurred_at)}</span>
    ),
  },
  {
    key: 'username',
    header: 'User',
    render: (row) => <span className="user-inline">@{row.username}</span>,
  },
  {
    key: 'kind',
    header: 'Type',
    render: (row) => kindChip(row.kind),
  },
  {
    key: 'transaction_ref',
    header: 'Reference',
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
    key: 'amount',
    header: 'Amount',
    align: 'right',
    render: (row) => <span className="money-positive">{formatMoney(row.amount)}</span>,
  },
];

export default function Dashboard() {
  const location = useLocation();
  const [range, setRange] = useState({ preset: 'today', from: '', to: '' });
  const [overview, setOverview] = useState(null);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [error, setError] = useState('');
  const [liveStatus, setLiveStatus] = useState('checking');
  const [reloadKey, setReloadKey] = useState(0);
  const [notice, setNotice] = useState(location.state?.notice || '');
  const pollAbort = useRef(null);
  const pollSeq = useRef(0);

  useEffect(() => {
    const controller = new AbortController();
    setOverview(null);
    setLoading(true);
    setError('');

    api
      .overview(range, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) setOverview(data);
      })
      .catch((requestError) => {
        if (!controller.signal.aborted && !isAbortError(requestError)) {
          setError(requestError?.message || 'Could not load the dashboard.');
        }
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoading(false);
      });

    return () => controller.abort();
  }, [range, reloadKey]);

  const refreshSilently = useCallback(async () => {
    pollAbort.current?.abort();
    const sequence = ++pollSeq.current;
    const controller = new AbortController();
    pollAbort.current = controller;
    setRefreshing(true);
    try {
      const data = await api.overview(range, controller.signal);
      if (!controller.signal.aborted) {
        setOverview(data);
        setError('');
      }
    } catch (requestError) {
      if (!isAbortError(requestError) && !controller.signal.aborted) {
        setError(requestError?.message || 'Could not refresh the dashboard.');
      }
    } finally {
      if (sequence === pollSeq.current) setRefreshing(false);
    }
  }, [range]);

  useEffect(
    () => () => {
      pollSeq.current += 1;
      pollAbort.current?.abort();
    },
    [],
  );

  const applyLiveRows = useCallback((rows) => {
    setOverview((current) => {
      if (!current || !Array.isArray(rows)) return current;

      let evoucherTotal = 0;
      let evoucherCount = 0;
      let saleTotal = 0;
      let saleCount = 0;

      const daily = rows
        .map((row) => {
          const day = dayKey(row.day);
          const kind = row.kind === 'sale' ? 'sale' : 'evoucher';
          const count = Number(row.count) || 0;
          const total = Number(row.total) || 0;
          if (kind === 'sale') {
            saleTotal += total;
            saleCount += count;
          } else {
            evoucherTotal += total;
            evoucherCount += count;
          }
          return { day, kind, count, total };
        })
        .filter((row) => row.day);

      return {
        ...current,
        daily,
        evoucher: { total: evoucherTotal, count: evoucherCount },
        sale: { total: saleTotal, count: saleCount },
      };
    });
  }, []);

  // Optional Neon realtime. It starts after the first overview render so it can
  // never block the page, and any failure falls back to the 20-second poll.
  useEffect(() => {
    let cancelled = false;
    let client = null;
    let subscription = null;
    let stop = null;
    setLiveStatus('checking');

    (async () => {
      try {
        const live = await api.live();
        if (cancelled) return;

        if (!live?.enabled || !live?.url) {
          setLiveStatus('polling');
          return;
        }

        const payload = await api.liveDashboard(range);
        if (cancelled) return;
        if (!payload?.sealed) {
          setLiveStatus('polling');
          return;
        }

        const { createRealtimeClient } = await import('@neon/realtime/client');
        if (cancelled) return;

        client = createRealtimeClient({ url: live.url });
        subscription = client.subscribe(payload.sealed);
        stop = subscription.onChange((snapshot) => {
          if (cancelled) return;
          if (snapshot.status === 'live') setLiveStatus('live');
          else if (snapshot.status === 'connecting') setLiveStatus('connecting');
          else if (snapshot.status === 'error' || snapshot.error) {
            setLiveStatus('polling');
            return;
          } else if (snapshot.status === 'stale') setLiveStatus('polling');

          if (snapshot.data) applyLiveRows(snapshot.data);
        });
      } catch {
        if (!cancelled) setLiveStatus('polling');
      }
    })();

    return () => {
      cancelled = true;
      stop?.();
      subscription?.unsubscribe();
      client?.close();
    };
  }, [range, applyLiveRows]);

  // Fallback polling. Stops automatically while the realtime subscription is live.
  useEffect(() => {
    if (liveStatus === 'live') return undefined;
    const timer = setInterval(() => {
      if (document.visibilityState === 'visible') refreshSilently();
    }, 20000);
    return () => {
      clearInterval(timer);
      pollSeq.current += 1;
      pollAbort.current?.abort();
      setRefreshing(false);
    };
  }, [liveStatus, refreshSilently]);

  const chartData = useMemo(() => {
    if (!overview?.range?.from || !overview?.range?.to) return [];
    const rows = new Map();
    for (const row of overview.daily || []) {
      rows.set(`${dayKey(row.day)}|${row.kind}`, row);
    }

    return dateRangeDays(overview.range.from, overview.range.to).map((day) => {
      const evoucher = rows.get(`${day}|evoucher`);
      const sale = rows.get(`${day}|sale`);
      return {
        day,
        label: formatDayLabel(day),
        fullLabel: formatDate(day),
        evoucher: Number(evoucher?.count) || 0,
        sale: Number(sale?.count) || 0,
        evoucherTotal: Number(evoucher?.total) || 0,
        saleTotal: Number(sale?.total) || 0,
      };
    });
  }, [overview]);

  const rangeLabel = formatRange(overview?.range);
  const hasData = Boolean(overview);

  return (
    <>
      <PageHeader
        title="Dashboard"
        subtitle="E-voucher receipts and airtime sales across your team."
        actions={
          <div className="dashboard-actions">
            <LiveStatus status={liveStatus} />
            <DateRange value={range} onChange={setRange} label="" />
          </div>
        }
      />

      {notice ? (
        <Alert kind="success" onDismiss={() => setNotice('')}>
          {notice}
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

      {loading && !hasData ? (
        <>
          <section className="stat-grid" aria-label="Loading summary">
            {Array.from({ length: 6 }).map((_, index) => (
              <StatCard key={index} label="Loading" loading />
            ))}
          </section>
          <div className="card content-skeleton">
            <span className="skeleton skeleton-heading" />
            <span className="skeleton skeleton-chart" />
          </div>
          <div className="card content-skeleton">
            <span className="skeleton skeleton-heading" />
            <span className="skeleton skeleton-chart skeleton-chart-short" />
          </div>
        </>
      ) : hasData ? (
        <>
          <section className="stat-grid" aria-label="Period summary">
            <StatCard
              label="Total users"
              value={formatNumber(overview.users?.total)}
              sub="Registered operator accounts"
              icon="users"
              tone="neutral"
            />
            <StatCard
              label="Active users"
              value={formatNumber(overview.users?.active)}
              sub="Can sign in and sync"
              icon="user"
              tone="green"
            />
            <StatCard
              label="E-voucher received"
              value={formatMoney(overview.evoucher?.total)}
              sub={`${formatNumber(overview.evoucher?.count)} vouchers received`}
              icon="ticket"
              tone="red"
              money
            />
            <StatCard
              label="Airtime sales"
              value={formatMoney(overview.sale?.total)}
              sub={`${formatNumber(overview.sale?.count)} sales recorded`}
              icon="phone"
              tone="slate"
              money
            />
            <StatCard
              label="Vouchers count"
              value={formatNumber(overview.evoucher?.count)}
              sub="E-voucher transactions"
              icon="ticket"
              tone="red"
            />
            <StatCard
              label="Sales count"
              value={formatNumber(overview.sale?.count)}
              sub="Airtime transactions"
              icon="reports"
              tone="slate"
            />
          </section>

          {refreshing ? (
            <p className="refresh-note">
              <Spinner size="sm" label="Refreshing" />
              Updating dashboard…
            </p>
          ) : null}

          <Card
            title="Daily activity"
            subtitle={rangeLabel ? `${rangeLabel} · ${overview.range?.timezone || ''}` : ''}
            actions={<span className="card-hint">Transactions per day</span>}
            className="chart-card"
            bodyClassName="chart-body"
          >
            <BarChart data={chartData} />
          </Card>

          <Card
            title="Recent transactions"
            subtitle="Latest e-voucher and sales activity in the selected period."
            bodyClassName="flush"
            className="recent-card"
          >
            <Table
              columns={RECENT_COLUMNS}
              rows={overview.recent || []}
              rowKey="id"
              emptyTitle="No transactions in this period"
              emptyText="Try a wider date range or ask operators to sync their devices."
              emptyIcon="ticket"
              ariaLabel="Recent transactions"
            />
          </Card>
        </>
      ) : null}
    </>
  );
}
