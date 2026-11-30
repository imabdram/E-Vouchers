/**
 * Small formatting and date helpers shared by the admin console.
 * No external date library: the API already returns date-only strings in the
 * operator's reporting time zone.
 */

const MONTHS_SHORT = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const MONTHS_LONG = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

const MONEY_FORMAT = new Intl.NumberFormat('en-US', {
  style: 'currency',
  currency: 'USD',
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const DATE_FORMAT = new Intl.DateTimeFormat('en-GB', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
});

const DATE_TIME_FORMAT = new Intl.DateTimeFormat('en-GB', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
  hour12: false,
});

export function formatMoney(value) {
  const number = Number(value);
  return MONEY_FORMAT.format(Number.isFinite(number) ? number : 0);
}

export function formatNumber(value) {
  const number = Number(value);
  return Number.isFinite(number)
    ? new Intl.NumberFormat('en-US').format(number)
    : '0';
}

export function isDateOnly(value) {
  return typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value);
}

export function parseDateOnly(value) {
  if (!isDateOnly(value)) return null;
  const [year, month, day] = value.split('-').map(Number);
  const date = new Date(year, month - 1, day);
  return Number.isNaN(date.getTime()) ? null : date;
}

export function toDate(value) {
  if (!value) return null;
  if (isDateOnly(value)) return parseDateOnly(value);
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

export function formatDate(value) {
  const date = toDate(value);
  return date ? DATE_FORMAT.format(date) : '—';
}

export function formatDateTime(value) {
  const date = toDate(value);
  return date ? DATE_TIME_FORMAT.format(date) : '—';
}

/** Short label for a chart x-axis bucket. */
export function formatDayLabel(day, granularity = 'day') {
  const date = parseDateOnly(day);
  if (!date) return day || '';
  if (granularity === 'month') {
    return `${MONTHS_SHORT[date.getMonth()]} ${date.getFullYear()}`;
  }
  return `${date.getDate()} ${MONTHS_SHORT[date.getMonth()]}`;
}

/** Longer, unambiguous label for tooltips and breakdown tables. */
export function formatBucketFull(day, granularity = 'day') {
  const date = parseDateOnly(day);
  if (!date) return day || '';
  if (granularity === 'month') {
    return `${MONTHS_LONG[date.getMonth()]} ${date.getFullYear()}`;
  }
  if (granularity === 'week') {
    return `Week of ${DATE_FORMAT.format(date)}`;
  }
  return DATE_FORMAT.format(date);
}

export function formatRange(range) {
  if (!range?.from || !range?.to) return '';
  if (range.from === range.to) return formatDate(range.from);
  return `${formatDate(range.from)} – ${formatDate(range.to)}`;
}

export function todayISO() {
  const now = new Date();
  const year = now.getFullYear();
  const month = String(now.getMonth() + 1).padStart(2, '0');
  const day = String(now.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export function monthStartISO(dateString = todayISO()) {
  return `${dateString.slice(0, 7)}-01`;
}

export function addDaysISO(dateString, days) {
  const date = new Date(`${dateString}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

/** Monday-based week start, matching PostgreSQL date_trunc('week'). */
export function startOfWeekISO(dateString) {
  const date = new Date(`${dateString}T00:00:00Z`);
  const day = date.getUTCDay() || 7;
  date.setUTCDate(date.getUTCDate() - (day - 1));
  return date.toISOString().slice(0, 10);
}

export function dateRangeDays(from, to) {
  if (!isDateOnly(from) || !isDateOnly(to) || from > to) return [];
  const days = [];
  let cursor = from;
  let guard = 0;
  while (cursor <= to && guard < 5000) {
    days.push(cursor);
    cursor = addDaysISO(cursor, 1);
    guard += 1;
  }
  return days;
}

/**
 * Fill every reporting bucket in the requested range with an explicit label.
 * The API only returns buckets that contain transactions.
 */
export function buildBuckets(from, to, granularity = 'day') {
  if (!isDateOnly(from) || !isDateOnly(to) || from > to) return [];

  if (granularity === 'week') {
    const seen = new Set();
    const buckets = [];
    for (const day of dateRangeDays(from, to)) {
      const bucket = startOfWeekISO(day);
      if (!seen.has(bucket)) {
        seen.add(bucket);
        buckets.push(bucket);
      }
    }
    return buckets;
  }

  if (granularity === 'month') {
    const buckets = [];
    let year = Number(from.slice(0, 4));
    let month = Number(from.slice(5, 7));
    const endYear = Number(to.slice(0, 4));
    const endMonth = Number(to.slice(5, 7));
    let guard = 0;
    while ((year < endYear || (year === endYear && month <= endMonth)) && guard < 5000) {
      buckets.push(`${year}-${String(month).padStart(2, '0')}-01`);
      month += 1;
      if (month > 12) {
        month = 1;
        year += 1;
      }
      guard += 1;
    }
    return buckets;
  }

  return dateRangeDays(from, to);
}

/**
 * Normalise a Realtime `date` value (string or Date) to YYYY-MM-DD.
 * Neon's default node-postgres parsers create date values at local midnight,
 * so local getters preserve the reported calendar day.
 */
export function dayKey(value) {
  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    return [
      value.getFullYear(),
      String(value.getMonth() + 1).padStart(2, '0'),
      String(value.getDate()).padStart(2, '0'),
    ].join('-');
  }
  if (typeof value === 'string') return value.slice(0, 10);
  return '';
}

export function kindLabel(kind) {
  if (kind === 'evoucher') return 'E-voucher';
  if (kind === 'sale') return 'Sale';
  return 'Transaction';
}

export function sourceLabel(source) {
  if (!source) return '—';
  if (source === 'sms') return 'SMS';
  if (source === 'statement') return 'Statement';
  if (source === 'manual') return 'Manual';
  return source.charAt(0).toUpperCase() + source.slice(1);
}

/** Mirrors server/lib/passwords.js so the user gets instant feedback. */
export function passwordProblem(password) {
  if (typeof password !== 'string' || password.length === 0) {
    return 'Password is required.';
  }
  if (password.length < 8) return 'Password must be at least 8 characters.';
  if (password.length > 200) return 'Password is too long.';
  if (!/[A-Za-z]/.test(password) || !/[0-9]/.test(password)) {
    return 'Password must include at least one letter and one number.';
  }
  return null;
}

export function initials(name) {
  const value = String(name || '').trim();
  if (!value) return '?';
  return value.slice(0, 2).toUpperCase();
}

export function classNames(...values) {
  return values.filter(Boolean).join(' ');
}

export function isAbortError(error) {
  return error?.name === 'AbortError';
}

function csvCell(value) {
  const text = value === null || value === undefined ? '' : String(value);
  if (/[",\r\n]/.test(text)) return `"${text.replaceAll('"', '""')}"`;
  return text;
}

/** Download a client-side CSV with an Excel-friendly BOM. */
export function downloadCsv(filename, header, rows) {
  const lines = [header, ...rows].map((row) => row.map(csvCell).join(','));
  const blob = new Blob([`\ufeff${lines.join('\r\n')}`], {
    type: 'text/csv;charset=utf-8;',
  });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = filename;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export async function copyText(text) {
  const value = String(text ?? '');
  if (!value) return false;

  if (navigator.clipboard?.writeText) {
    try {
      await navigator.clipboard.writeText(value);
      return true;
    } catch {
      // Fall through to the legacy path.
    }
  }

  try {
    const textarea = document.createElement('textarea');
    textarea.value = value;
    textarea.setAttribute('readonly', '');
    textarea.style.position = 'fixed';
    textarea.style.opacity = '0';
    document.body.appendChild(textarea);
    textarea.select();
    const copied = document.execCommand('copy');
    textarea.remove();
    return copied;
  } catch {
    return false;
  }
}
