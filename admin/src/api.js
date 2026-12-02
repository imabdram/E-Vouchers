/**
 * Same-origin API client for the admin console.
 *
 * Every request uses the HttpOnly session cookie. No API host is ever
 * hard-coded: in development Vite proxies /api to localhost:8787 and in
 * production the Express server serves the built console itself.
 */

const API_BASE = '/api';
export const UNAUTHORIZED_EVENT = 'evouchers:unauthorized';

export class ApiError extends Error {
  constructor(message, status = 0, data = null) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.data = data;
  }
}

async function request(path, { method = 'GET', body, signal } = {}) {
  const headers = { Accept: 'application/json' };
  let payload;

  if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }

  let response;
  try {
    response = await fetch(`${API_BASE}${path}`, {
      method,
      credentials: 'include',
      headers,
      body: payload,
      signal,
    });
  } catch (error) {
    if (error?.name === 'AbortError') throw error;
    throw new ApiError(
      'Could not reach the server. Check your connection and try again.',
      0,
    );
  }

  let data = null;
  if (response.status !== 204) {
    const text = await response.text();
    if (text) {
      try {
        data = JSON.parse(text);
      } catch {
        data = { error: 'The server returned an unexpected response.' };
      }
    }
  }

  if (!response.ok) {
    const message =
      data?.error ||
      (response.status === 401
        ? 'Your session has expired. Please sign in again.'
        : `Request failed (${response.status}).`);
    if (response.status === 401 && typeof window !== 'undefined') {
      window.dispatchEvent(new CustomEvent(UNAUTHORIZED_EVENT));
    }
    throw new ApiError(message, response.status, data);
  }

  return data;
}

function rangeQuery(range, extra = {}) {
  const params = new URLSearchParams();

  if (range?.preset === 'custom' || (!range?.preset && range?.from && range?.to)) {
    if (range.from) params.set('from', range.from);
    if (range.to) params.set('to', range.to);
  } else if (range?.preset) {
    params.set('range', range.preset);
  }

  for (const [key, value] of Object.entries(extra)) {
    if (value !== undefined && value !== null && value !== '') {
      params.set(key, value);
    }
  }

  return params.toString();
}

export const api = {
  login(username, password, signal) {
    return request('/auth/login', {
      method: 'POST',
      body: { username, password },
      signal,
    });
  },

  me(signal) {
    return request('/auth/me', { signal });
  },

  logout() {
    return request('/auth/logout', { method: 'POST' });
  },

  changePassword(currentPassword, newPassword) {
    return request('/auth/change-password', {
      method: 'POST',
      body: { currentPassword, newPassword },
    });
  },

  forgotPassword(email) {
    return request('/auth/forgot-password', {
      method: 'POST',
      body: { email },
    });
  },

  resetPassword(token, newPassword) {
    return request('/auth/reset-password', {
      method: 'POST',
      body: { token, newPassword },
    });
  },

  overview(range, signal) {
    return request(`/admin/overview?${rangeQuery(range)}`, { signal });
  },

  users({ search = '', status = '', range } = {}, signal) {
    return request(
      `/admin/users?${rangeQuery(range, { search, status })}`,
      { signal },
    );
  },

  createUser({ username, email, password }) {
    return request('/admin/users', {
      method: 'POST',
      body: { username, email, password },
    });
  },

  updateUser(id, changes) {
    return request(`/admin/users/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: changes,
    });
  },

  resetUserPassword(id) {
    return request(
      `/admin/users/${encodeURIComponent(id)}/reset-password`,
      { method: 'POST' },
    );
  },

  user(id, signal) {
    return request(`/admin/users/${encodeURIComponent(id)}`, { signal });
  },

  reports({ range, userId = '', kind = '', granularity = 'day', limit = 200 } = {}, signal) {
    return request(
      `/admin/reports?${rangeQuery(range, { userId, kind, granularity, limit })}`,
      { signal },
    );
  },

  live(signal) {
    return request('/admin/live', { signal });
  },

  liveDashboard(range, signal) {
    return request(`/admin/live/dashboard?${rangeQuery(range)}`, {
      method: 'POST',
      signal,
    });
  },
};
