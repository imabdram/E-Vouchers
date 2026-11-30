# E-Vouchers — multi-user system

An Android app for field staff, an admin-only web console, and a central
PostgreSQL database on **Neon**.

```
 Android app (Flutter)                 Admin console (React)
 login + SMS inbox + sync              Dashboard · Users · Reports
          │                                      │
          └──────────── HTTPS / JSON ────────────┘
                              │
                     Node API (Express)
                     sessions, roles, sync,
                     reports, password reset
                              │
                    Neon PostgreSQL + Realtime
```

The app is still the existing E-Vouchers app: it reads 913 SMS messages, keeps
E-voucher receipts and airtime sales separate, and works offline. It now signs
in, stores records per user, and synchronises with the server.

## What is where

| Path | What it is |
| --- | --- |
| `lib/` | Flutter app (login, session, SMS parsing, SQLite, sync, screens) |
| `server/` | Express API, Neon access, auth, migrations, seed and smoke scripts |
| `admin/` | React + Vite admin console (Dashboard, Users, Reports) |
| `server/db/migrations/` | Versioned SQL; applied by `npm run migrate` |
| `neon.ts` | Neon services policy (Postgres + Realtime) |
| `.env.local` | Neon-produced connection strings and local app settings — **never commit** |

## Quick start (local)

Prerequisites: Node 20+, Flutter 3.19+, and a linked Neon project.

```bash
# 1. Neon: link + pull env + apply the service policy (already done in this repo)
neon init -y --org-id <org> --project-id <project> --branch production \
  --services postgres,realtime
neon deploy

# 2. Install and apply the database schema
npm install
npm run migrate

# 3. Provision the first administrator (prints the temporary password once)
#    PowerShell: $env:ADMIN_USERNAME="admin"; $env:ADMIN_PASSWORD="..."
ADMIN_USERNAME=admin ADMIN_PASSWORD='choose-a-temporary-password' npm run seed:admin

# 4. Build and start the API + admin console
npm run build      # Vite -> admin/dist
npm start          # http://localhost:8787
```

The admin console is then at `http://localhost:8787` (login page). The API is
under `/api`.

### Latency

The Neon project is in `us-east-2`; a warm round trip is ~250 ms. The server
keeps the compute warm with a `select 1` every four minutes (`DB_KEEPALIVE=true`,
set `false` to allow auto-suspend and accept a multi-second first sign-in).
Admin reads are cached for 8–10 seconds and session checks for 30 seconds;
every write clears the cache immediately. First sign-in after a long idle
period is still the slowest request — that is Neon waking the compute.

### Local environment variables (`.env.local`)

```dotenv
DATABASE_URL=postgresql://...          # pooled, from neon deploy
DATABASE_URL_UNPOOLED=postgresql://... # direct, used for migrations
NEON_REALTIME_URL=wss://...
NEON_REALTIME_SECRET=...               # server-only
PORT=8787
APP_ORIGIN=http://localhost:8787
SESSION_COOKIE_SECURE=false            # true behind HTTPS
ALLOW_DEV_RESET_LINK=true              # dev only: returns reset link when no email provider
RESEND_API_KEY=                        # optional; enables reset emails
MAIL_FROM=E-Vouchers <no-reply@example.com>
```

`ADMIN_USERNAME` / `ADMIN_PASSWORD` are used only by `seed:admin`, never by the
running server.

## Android app

The app package is `com.evouchers.app` — separate from the old ICC Record
Scanner, so it installs alongside it.

```bash
cd <repo>
flutter pub get
flutter test
flutter build apk --release \
  --dart-define=API_BASE_URL=https://your-api.example.com
```

- The emulator default API is `http://10.0.2.2:8787`.
- A physical phone needs a reachable address, for example
  `--dart-define=API_BASE_URL=http://192.168.1.20:8787` on the same Wi-Fi.
- In production use an **HTTPS** URL. Cleartext is allowed only to keep local
  development simple.
- The first sign-in claims any pre-account vouchers already on the phone, then
  uploads them to the new API. Nothing is deleted.

### SMS rules

| SMS | Stored as |
| --- | --- |
| `You received Airtime ... Amount is $+6.00` | E-voucher receipt |
| `You sell $+0.50 of airtime to 717964546 ...` | Airtime sale |
| commission / balance lines | ignored |
| failed / unsuccessful messages | ignored |
| incoming transfer / voucher | counted |

### Statement import (fills missing SMS)

Settings → **Import operator statement** accepts the operator's `.xls` / `.xlsx`
"Airtime Account for Agent" export.

- Reads only completed `Airtime Transfer for Sales-Rep to Any Reseller` rows with
  a positive `Paid In`; bundle reversals are skipped.
- Matches a row to an SMS by **Receipt No. = TransactionID**, with an exact
  timestamp + amount fallback for very old rows. Re-importing the same file is
  idempotent.
- Missing vouchers are stored with a `statement:` id, tagged `IMPORTED`, and
  synchronised like any other voucher.

The two categories are stored and reported separately. They are never added
into one financial total. `TransactionID` is stored for de-duplication; the
server also has a unique constraint on `(user_id, kind, transaction_ref)` and on
`(user_id, kind, external_id)`.

### App screens

| Tab | Contents |
| --- | --- |
| Home | This month's total, today, averages, daily chart, recent receipts |
| Daily | Any date: total, count, average and every transaction that day |
| Monthly | Any past month: totals, daily chart, per-day transaction breakdown, Excel export |
| History | Every received e-voucher, Today / This month / All time, imported tag |
| Settings | Account, SMS access, statement import, counting rules, about |

**No Customers tab.** Sender identities are no longer displayed; every received
e-voucher is shown as **You**. The original `customer`/`customer_name` values are
still stored and synced, but not ranked or shown.

### Statement import (Settings)

The operator's legacy `.xls` / `.xlsx` "Airtime Account for Agent" export can be
imported from **Settings → Import operator statement**. It fills vouchers that
never arrived as an SMS.

- Only `Completed` rows with `Paid In > 0` and reason `Airtime Transfer ...` are
  eligible. `Bundle Purchase Reversal` rows are skipped.
- Matching is by **Receipt No. = transaction_ref**, with a timestamp + amount
  fallback for legacy rows whose SMS is gone.
- Existing SMS receipts are never added twice; re-importing the same file is
  idempotent.
- Imported rows use `external_id = statement:<receipt>`, `source = statement`,
  are marked **IMPORTED** in History, and sync to the API like SMS rows.

## Accounts and security

- No public registration. Only an administrator creates users.
- Username required and unique; **email optional**.
- Passwords hashed with **scrypt** (per-password salt); plaintext is never stored.
- Admin sessions are HttpOnly, SameSite=Lax cookies; Android uses a random
  bearer token (SHA-256 hash stored server-side), kept in encrypted storage.
- Inactive accounts are rejected on login **and** on every authenticated request.
- First sign-in after an admin-issued temporary password forces a password change.
- Password reset: random single-use token, only its SHA-256 hash stored, 30-minute
  expiry, previous tokens invalidated, all sessions revoked after use.
- No account-existence disclosure on the forgot-password endpoint.
- Login and reset requests are rate-limited; admin actions are audited.
- Authorization is enforced on the server; hiding UI is never the control.
- Users can only read their own transactions — every `/api/me` query is scoped
  by the authenticated user id, never by a client-supplied id.
- Admins can see combined data only through `/api/admin/*`.

### Administrator recovery

If the admin has no email, run the seed script again with `ADMIN_RESET=1` on the
server host:

```bash
ADMIN_USERNAME=admin ADMIN_PASSWORD='new-temporary-password' ADMIN_RESET=1 npm run seed:admin
```

## Admin console

Exactly three sections:

1. **Dashboard** — total/active users; E-voucher received and airtime sales
   (money + count, always separate); daily activity chart; recent transactions;
   today / this week / this month / custom ranges. Live updates use Neon
   Realtime; failures fall back to a 20-second refresh.
2. **Users** — search by username/email, create user with a one-time temporary
   password, edit email, reset password, activate/deactivate, open a user report.
3. **Reports** — combined or individual user, date range, day/week/month
   grouping, All/E-voucher/Sales filter, split totals, period breakdown,
   transaction list and CSV export.

The site is responsive (desktop sidebar, mobile top/bottom navigation) and uses
the same light / navy / red design language as the app.

## API summary

| Method | Path | Auth | Purpose |
| --- | --- | --- | --- |
| POST | `/api/auth/login` | public | username + password; cookie (web) or token (`X-Client: android`) |
| GET | `/api/auth/me` | session | current user |
| POST | `/api/auth/logout` | session | revoke session |
| POST | `/api/auth/change-password` | session | own password |
| POST | `/api/auth/forgot-password` | public | generic response; emails a link if configured |
| POST | `/api/auth/reset-password` | public | consume one-time token |
| GET | `/api/admin/overview` | admin | dashboard cards + daily series |
| GET | `/api/admin/users` | admin | list with totals and status |
| POST | `/api/admin/users` | admin | create account (returns temp password once) |
| PATCH | `/api/admin/users/:id` | admin | email / active flag |
| POST | `/api/admin/users/:id/reset-password` | admin | issue a temp password |
| GET | `/api/admin/users/:id` | admin | individual totals + recent |
| GET | `/api/admin/reports` | admin | combined/individual report |
| GET | `/api/admin/audit` | admin | recent admin actions |
| GET | `/api/admin/live` | admin | realtime URL/availability |
| POST | `/api/admin/live/dashboard` | admin | sealed daily-totals query |
| POST | `/api/sync/transactions` | user | idempotent batch upload |
| GET | `/api/me/summary` | user | own totals + daily |
| GET | `/api/me/transactions` | user | own transaction history |
| GET | `/api/health` | public | database liveness |

## Database

Normalised schema in `server/db/migrations/001_init.sql`:

`users`, `sessions`, `password_reset_tokens`, `transaction_types`,
`transactions`, `audit_logs`, plus `schema_migrations`.

Every transaction has `user_id`, `kind` (`evoucher` or `sale`), amount, local
timestamp, optional operator `transaction_ref`, external id and source. The
migration is additive; no existing Android data is touched by deploying it.

```bash
npm run migrate   # applies pending files once, in order
```

## Tests

```bash
npm test                                   # backend unit tests
npm run build                              # admin production build
SMOKE_ADMIN_USER=admin SMOKE_ADMIN_PASS=... node server/scripts/smoke.js
flutter test                               # parser + screen tests
```

The smoke script creates temporary users, pushes vouchers and sales, checks
duplicate handling, per-user isolation, admin-only access, password reset,
session revocation, inactive-login rejection and audit logging, then removes its
own data.

## Deployment notes

- Host the Node API on a Node runtime with HTTPS (Render, Fly, Railway, a VPS,
  Neon Functions, etc.). `npm start` serves both the API and `admin/dist`.
- Set `APP_ORIGIN` to the public HTTPS origin and `SESSION_COOKIE_SECURE=true`.
- Set `RESEND_API_KEY` and `MAIL_FROM` to enable emailed reset links.
- Never expose `DATABASE_URL` or `NEON_REALTIME_SECRET` to the browser.
- `neon deploy` has already applied the Postgres + Realtime policy to the
  `production` branch.

## Known limitations

- No email provider is configured in this workspace yet; reset links are logged
  server-side and returned as a development link locally.
- The admin console has no self-service email change for the admin account; use
  the seed script for recovery, or add an email through the database.
- The Android app is a **single-user device** in practice: the first account to
  sign in claims pre-account local vouchers. Two people sharing one phone would
  share that local inbox history.
