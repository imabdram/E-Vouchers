# E-Vouchers Admin Console

Admin-only web console for the E-Vouchers system. It is a React 19 + React
Router 7 app built with Vite and plain CSS. The API is always called same-origin
under `/api`; the browser never receives a database URL or API secret.

## Routes

| Route | Purpose |
| --- | --- |
| `/login` | Username/password sign-in (no registration link). |
| `/forgot` | Request a password reset email. |
| `/reset?token=…` | Choose a new password from a reset link. |
| `/change-password` | Change the current password; also forced after a temporary-password sign-in. |
| `/` | Dashboard: summary cards, daily SVG bar chart and recent transactions. |
| `/users` | Search/filter operator accounts, create users, edit email, reset passwords, activate/deactivate. |
| `/reports` | Combined or per-user reports, date range, granularity and type filters, breakdown, transactions and CSV export. |

Access control: the app calls `GET /api/auth/me` on load. A `401` sends the
visitor to `/login`; `mustChangePassword` redirects to `/change-password` until
the password is changed; any authenticated account whose `role` is not `admin`
sees an access-denied screen with a sign-out action.

## Development

From the project root (dependencies are already declared in the root
`package.json`; do not install a second set of packages inside `admin/`):

```bash
npm run dev:admin
```

This starts Vite on `http://localhost:5173` and proxies `/api` to the API at
`http://localhost:8787`. Start the API separately with `npm run dev`.

## Production build

```bash
npm run build
```

The root script runs `vite build --config admin/vite.config.js`. Vite's root is
`admin/`, so the output is written to `admin/dist` (the folder `server/app.js`
serves). The site is a normal SPA and the Express server falls back to
`admin/dist/index.html` for client-side routes.

## Live updates

The dashboard dynamically imports `createRealtimeClient` from
`@neon/realtime/client`. When `GET /api/admin/live` reports realtime as enabled,
the page asks `POST /api/admin/live/dashboard` for a sealed query and subscribes
to the daily totals. Those totals update the chart and the E-voucher/sales cards
without reloading the page.

The integration is intentionally optional: it starts after the first dashboard
paint and any failure, disabled configuration or missing sealed query falls back
to re-fetching `/api/admin/overview` every 20 seconds while the tab is visible.
The status pill reads `Live` for a realtime subscription or `Live · polling`
when the fallback is active. Recent-transaction rows are refreshed by the polling
fallback; the sealed query only carries daily totals.

## API contract

All requests use `credentials: 'include'` and JSON. The implemented endpoints
are the ones in the project brief:

- `POST /api/auth/login`, `GET /api/auth/me`, `POST /api/auth/logout`
- `POST /api/auth/change-password`, `POST /api/auth/forgot-password`,
  `POST /api/auth/reset-password`
- `GET /api/admin/overview`, `GET /api/admin/live`,
  `POST /api/admin/live/dashboard`
- `GET/POST /api/admin/users`, `PATCH /api/admin/users/:id`,
  `POST /api/admin/users/:id/reset-password`, `GET /api/admin/users/:id`
- `GET /api/admin/reports`

## Notes

- Money is formatted as `$1,234.50`; dates as `29 Nov 2026` and
  `29 Nov 2026, 07:50`.
- CSV export is generated entirely in the browser from the current report
  result (date, user, type, amount, transaction ref, source, customer).
- `devResetUrl` returned by the forgot-password endpoint is only displayed when
  Vite runs in development mode (`import.meta.env.DEV`); production builds never
  render it.
- No customer, record or outlet screens are linked from this console.
