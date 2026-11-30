import { env } from '../env.js';

/**
 * Date-only helpers. Vouchers are reported in the operator's local time zone,
 * so "today" must mean today there, not in UTC.
 */

export function localDateString(date = new Date(), timeZone = env.appTimezone) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const get = (type) => parts.find((part) => part.type === type)?.value;
  return `${get('year')}-${get('month')}-${get('day')}`;
}

export function offsetAt(date, timeZone = env.appTimezone) {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone,
    timeZoneName: 'longOffset',
  }).formatToParts(date);
  const value = parts.find((part) => part.type === 'timeZoneName')?.value || 'GMT+00:00';
  return value.replace('GMT', '') || '+00:00';
}

export function addDays(dateString, days) {
  const date = new Date(`${dateString}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

export function isDateOnly(value) {
  return typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value);
}

function startOfWeek(dateString) {
  const date = new Date(`${dateString}T00:00:00Z`);
  const day = date.getUTCDay() || 7; // Monday = 1
  date.setUTCDate(date.getUTCDate() - (day - 1));
  return date.toISOString().slice(0, 10);
}

export function resolveRange(query = {}, timeZone = env.appTimezone) {
  const preset = String(query.range || '').toLowerCase();
  const today = localDateString(new Date(), timeZone);
  let from = query.from;
  let to = query.to;

  if (!isDateOnly(from) || !isDateOnly(to)) {
    if (preset === 'week') {
      from = startOfWeek(today);
      to = today;
    } else if (preset === 'month') {
      from = `${today.slice(0, 7)}-01`;
      to = today;
    } else {
      from = today;
      to = today;
    }
  }

  if (from > to) [from, to] = [to, from];

  // Inclusive date-only end for the UI; exclusive timestamp end for SQL.
  const nextDay = addDays(to, 1);
  const offset = offsetAt(new Date(), timeZone);
  const startUtc = new Date(`${from}T00:00:00${offset}`);
  const endUtc = new Date(`${nextDay}T00:00:00${offset}`);

  return {
    from,
    to,
    nextDay,
    startUtc,
    endUtc,
    timeZone,
    preset,
  };
}

export function localDateSql(column, timeZone = env.appTimezone) {
  // $1 is the time zone; callers pass it as a parameter.
  return `(${column} at time zone $1)::date`;
}
