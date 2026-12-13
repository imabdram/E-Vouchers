# E-Vouchers — full description of the app

Written from the current source on branch `main` (commit `1ad5ca2` and later
performance work). Score: the code at `ICCRecordScanner/lib`, the API at
`ICCRecordScanner/server`, the console at `ICCRecordScanner/admin`.

---

## 1. What the app is

E-Vouchers turns the operator's SMS on an airtime seller's phone into books.

The seller receives two kinds of text messages from the mobile operator:

1. **E-voucher received** — money paid in to the seller's own EVC wallet.
2. **Airtime sale confirmed** — money sent out to a customer's number.
3. **Reversal notice** — the operator undoes a sale and credits the seller back.

The app reads those messages, stores them on the phone, and presents:

- how much came in today / this month / any past month,
- who bought (from the sale messages), how often, and how much,
- new customers, and regulars who stopped buying,
- monthly reports with charts and Excel export,
- optionally, a copy on the server with an admin console.

Everything can run **offline with no login**, or **online with a login** and a
server copy.

---

## 2. The two editions

| | Offline | Online |
|---|---|---|
| Package | `com.evouchers.app.offline` | `com.evouchers.app` |
| Login | none | username + password |
| Server | none | API on Vercel, database on Neon Postgres |
| Sync | none | push/pull after every refresh |
| Build flag | `--dart-define=OFFLINE=true` | `--dart-define=API_BASE_URL=…` |

Both install side by side. Both share the same code; `main.dart` picks the
root widget: `OfflineApp` (no session) or `_SessionGate` (login → HomeShell).

---

## 3. How messages are read and parsed

### 3.1 Reading the inbox (Android, Kotlin)

`android/app/src/main/kotlin/com/evouchers/app/MainActivity.kt` exposes a
method channel `icc_record_scanner/sms` with one method, `readVouchers`.

- Query: `content://sms/inbox`
- Selection: `address IN ('913') OR body LIKE '%252710000040%' OR body LIKE '%itairtime to%' OR body LIKE '%Reversal of transaction%'`
- Columns: `_id`, `address`, `body`, `date`, newest first.
- **No row limit** — the whole inbox is returned so old months are complete.
- Permission: `READ_SMS`, requested through `permission_handler` only when the
  user opens a data screen.

Parsing itself happens in Dart, so it is unit-tested without a device.

### 3.2 Voucher parser — `parseVoucherMessage`

Accepts a message only if it contains `you received` and not `failed` /
`not successful`. Extracts:

- date/time via `on dd/mm/yyyy hh:mm:ss`
- amount via `Amount is $+X.XX`
- payer via `from <digits> - <name> on …` (falls back to `252710000040`)

Commission and balance lines are deliberately ignored — summing them would
inflate totals. Comment block at the top of `lib/vouchers.dart` documents this.

### 3.3 Sale parser — `parseSaleMessage`

Format:
```
04357400000030142714 confirmed. You sell $+0.50 of airtime to 717108790
on 06-12-2026 at 08:15:02 New EVC balance is $+5.95.
```
Extracts amount, customer number, `dd-mm-yyyy hh:mm:ss`, and the TransactionID
— which can be at the **start** of the message (legacy) or after
`TransactionID is` (newer). A reversal message is explicitly rejected here.

### 3.4 Reversal parser — `parseReversalMessage`

Format:
```
Reversal of transaction 04357400000030142714 has been successfully reversed
on 06/12/2026 at 09:19:05, TransactionID is 04357500000030145565,
and $+0.50 is credited to your CPS account. New CPS account balance is $+4.95.
```
Captures the **original** TransactionID and the credited amount. It is stored as
a negative row in the same `sales` table with `reversed = 1`, pointing at the
original sale. A reversal can arrive from a different shortcode, which is why
the native query also matches the literal text.

---

## 4. Local storage

`lib/db_schema.dart`, sqflite, database `evouchers.db`, **schema version 9**.

**vouchers**

| column | type | notes |
|---|---|---|
| message_id | text PK | SMS `_id`, `statement:…` for imported rows |
| amount | real | |
| received_at | text | ISO |
| customer, customer_name | text | raw sender from the message |
| user_id | text | owner (local / server user) |
| transaction_ref | text | operator id |
| synced | integer | 0/1 for the online push |
| source | text | `sms` or `statement` |

**sales**

| column | type | notes |
|---|---|---|
| message_id | text PK | |
| user_id | text | |
| amount | real | positive for a sale, positive for a reversal row too |
| occurred_at | text | ISO |
| customer | text | buyer's number |
| transaction_ref | text | TransactionID of the sale the row points at |
| reversed | integer | 1 = this row is a reversal |
| synced | integer | |

Indexes on `vouchers(received_at)`, `vouchers(user_id, received_at)`,
`sales(user_id, occurred_at)`, `sales(transaction_ref)`.

**Migration strategy:** `createSchema` creates tables then runs
`ensureColumns`, which `pragma table_info`s and `alter table … add column` for
anything missing. It runs on every open. This exists because a shipped build
once failed with `table vouchers has no column named synced`; the regression test
lives in `test/db_migration_test.dart`. A second, similar regression — an index
on a column that did not exist yet — was fixed and pinned by a test that opens
a v8 database file and upgrades it.

---

## 5. Reports and statistics

All in `lib/vouchers.dart`, pure functions over lists, so they are tested
directly.

### 5.1 MonthReport (E-Vouchers budgets)

`buildMonthReport(vouchers, year, month)` → total, count, `byDay`,
`byDayCount`, `senders`, averages per day and per voucher.

### 5.2 CustomerReport (Customers tab)

Built from **sale messages**, not vouchers.

- Each sale is netted against reversals that reference its TransactionID.
- `total` = sales − reversals received this month.
- `count` = sales, `customers` = distinct buyers.
- `todayTotal/todayCount` and `todayReversalTotal/todayReversalCount` for the
  small boxes.
- `byAmount` (biggest payer first) and `byFrequency` (most purchases first).
- `boughtOnce` — exactly one purchase this month **and none in the 90 days
  before it** (a genuine newcomer). `newToday` counts those whose first
  purchase is today.
- `longGone` — exactly one purchase this month, **at least 2 purchases in the
  previous 90 days**, and nothing after (a regular who stopped coming).
- A sale that was reversed is never a purchase, so it can never create a
  newcomer or a long-gone regular.

### 5.3 Search matching — `customerMatches`

Digits only, a leading 0 ignored, spaces and dashes ignored, names matched
case-insensitively, and a tail match so an international form (`25271…`) and a
local form (`0717…`) find the same person.

---

## 6. Screens

### 6.1 Login (online only) — `login_screen.dart`
Username + password, forgot-password flow (server emails a reset token),
forced password change when `must_change_password` is true.

### 6.2 Home — `dashboard_screen.dart`
- Red hero card: **THIS MONTH** total with the month name, **TODAY** figure,
  **AVG/DAY**.
- **Goal card** — monthly target (presets 250/500/750/1000/1250/1500/custom),
  progress bar, remaining, and "per day for the next N days".
- Earnings chart for the month.
- **Recent** vouchers list.
- Sync footer for the online edition; permission card when SMS access is denied;
  error card with Retry.
- Loading skeleton while the first database read runs.

### 6.3 Daily — `daily_report_screen.dart`
Date arrows, calendar picker, a 7-day strip with activity dots, day total,
per-day transaction list, and the day's export.

### 6.4 Monthly — `monthly_report_screen.dart`
Month arrows, four stat cards (Total, Vouchers, Average/day, Average/voucher),
daily earnings chart, Senders list (who the vouchers came from), and Excel
export from the header.

### 6.5 Customers — `customers_screen.dart` (largest screen, ~1,550 lines)
One tab row: **Most frequent · Most paid · Bought once**.

- **Ranking pages**: month totals (sales + today, customers + new today), the
  reversal strip (this month / today), the #1 highlight card that matches the
  page, then the ranked table. Rows show rank, name or number, sales count and
  average, a share bar, and the net amount. Paged 10 at a time.
- **Bought once page**: its own bar (Bought once · Long gone, with counts), the
  rule in small text, and the table. Rows show the name/number, "first buy …"
  or "last time …", and the amount.
- Month pill `‹ Dec 2026 ›` and the search box share one row.
- Tap a row → **customer sheet**: net sales, sales count, reversals, Call
  (`tel:`), rename, and the full transaction history with reversed rows marked.
- Long-press a row → rename dialog, without opening the sheet.
- Names are stored on the phone only (`lib/customer_names.dart`, secure
  storage), never uploaded.

### 6.6 Settings — `settings_screen.dart`
SMS access status and "Scan inbox now", operator statement import (.xls),
"what is counted" explanation, About, change password / sign out (online).

### 6.7 Menu drawer — `app_menu_drawer.dart`
User, change password, About, support contacts `0717102026 / 0716408296`,
version, log out (online) / offline note.

### 6.8 Statement import — `statement_import.dart` + screen
Reads the operator's `.xls`, matches rows by receipt number with a
timestamp+amount fallback, imports only what is missing, skips reversals, and
tags imported rows `IMPORTED`. This fills gaps when SMS were deleted.

### 6.9 Export — `report_export.dart`
Excel workbook per month with four sheets: Summary, Daily, Senders,
Transactions. Shared through the system share sheet.

---

## 7. State and performance

- `lib/state.dart` — one `AppState` (`ChangeNotifier`) holds vouchers, sales,
  loading/syncing flags, and every derived number.
- **Memoised**: month → vouchers, month → total, day → vouchers, month →
  CustomerReport (invalidated when names change), live (non-reversed) sales.
  All caches are dropped in one place, `_setData`, so they cannot go stale.
- `lib/instrumented_tab.dart` — each tab subscribes to `AppState` itself. Before
  this, a data refresh rebuilt the shell but left a tab showing old numbers.
- Only the visible tab is built (`Offstage` + `TickerMode` in `main.dart`), so
  a data change costs one tab, and first launch does not build all four.
- The search box rebuilds alone via `ValueListenableBuilder`; typing does not
  recompute the report.
- Loading skeletons (`lib/widgets.dart`) replace blank pages on first read.

Measured on a 100,000-row history: one customer report ≈ 200 ms before
memoising; it is now computed once per month per data load.

---

## 8. Server and admin console (online edition)

**API** (`server/`, Express, deployed as a Vercel function via `api/index.js`):

- `POST /auth/login`, `/auth/logout`, `/auth/change-password`,
  `/auth/forgot-password`, `/auth/reset-password`, `GET /auth/me`
- `POST /sync/transactions` — batch upsert, max 500 per call, de-duplicated by
  `(user_id, kind, external_id)` and by `transaction_ref`
- `GET /me/summary`, `GET /me/transactions`
- `GET /admin/overview|users|users/:id|reports|audit`, `POST /admin/users`,
  `PATCH /admin/users/:id`, `POST /admin/users/:id/reset-password`,
  `POST /admin/live/dashboard` (SSE)

Sessions are cookie-based, hashed tokens in `sessions`, rate-limited login.

**Database** (Neon Postgres, `server/db/migrations/001_init.sql`):
`users`, `sessions`, `password_reset_tokens`, `transaction_types`,
`transactions`, `audit_logs`, with indexes on user/time and kind/time.

**Admin console** (`admin/`, React + Vite, built into `public/console`):
Dashboard (live), Users (create, activate, reset password), Reports (totals,
series, customer ranking, per-user table with sorting and search), plus
change/forgot/reset password pages.

---

## 9. Testing and build

- `flutter analyze` — clean.
- `flutter test` — **59 Dart tests**: voucher/sale/reversal parsing, month and
  customer reports (including later-month reversals), search rules,
  statement import planning, database migration from v5 and v8, state caching,
  and widget tests for each screen.
- `npm test` — 3 server unit tests.
- Build: `flutter build apk --release --dart-define=OFFLINE=true` and with
  `--dart-define=API_BASE_URL=https://e-vouchers.vercel.app`. Artifacts land in
  `output/E-Vouchers-Offline.apk` and `E-Vouchers-Online.apk`.

---

## 10. Known limits and weak spots

Ordered by how much they would hurt in daily use.

1. **The phone is the only source.** If SMS are deleted or the phone is lost,
   the local history is gone unless the statement importer fills it. Nothing is
   backed up automatically in the offline edition.
2. **Sync does not carry reversals or names.** `sync_service.dart` pushes only
   vouchers and plain sales; reversal rows are not sent, and the replayed
   `transaction_ref`/`reversed` flags are not pulled back. Server totals can
   therefore disagree with the phone.
3. **No per-customer notes or tags.** Only a name is stored, and only on that
   device.
4. **No date-range export.** Export is per month and per day, not arbitrary
   ranges; the customer sheet cannot be exported at all.
5. **One message format family.** Parsers are regexes against the operator's
   wording; a format change silently drops those messages into the
   "unrecognised" count. There is no in-app screen showing unrecognised
   messages yet — only `SmsSyncResult.unrecognised` held in memory.
6. **Names are not searchable across months.** The search box filters the open
   month only; there is no "find this customer in the whole history" view.
7. **No notifications.** Nothing tells the seller a big sale arrived, a goal was
   hit, or new messages were found.
8. **Statement import is `.xls` only** and column names are assumed; `.xlsx` and
   a preview step before import are missing.
9. **Online session handling is minimal** — no refresh token, no offline queue
   beyond the `synced` flag, and a failed pull is only surfaced as an error
   string.
10. **Accessibility gaps.** Small 10–10.5 pt caption text in several places,
    colour-only status (green vs red), and no screen-reader labels on the
    chart or the progress bars.
11. **The Customers screen is a single 1,552-line file.** It works and is
    tested, but it is the hardest file in the repo to change safely; splitting
    it per page would help.
12. **Goal and names live in secure storage**, which is not backed up by
    Android auto-backup — a factory reset loses them.

---

## 11. Where to find things

| Concern | File |
|---|---|
| Message formats and parsers | `lib/vouchers.dart` (top comment block) |
| Reports and customer logic | `lib/vouchers.dart` § customer report |
| Local schema and migration | `lib/db_schema.dart` |
| Derived numbers and caching | `lib/state.dart` |
| Screens | `lib/screens/` |
| Theme and spacing | `lib/app_theme.dart`, `lib/spacing.dart` |
| Shared widgets, skeletons | `lib/widgets.dart` |
| API routes | `server/routes/` |
| Database migration | `server/db/migrations/001_init.sql` |
| Admin console | `admin/src/pages/` |
| Tests | `test/`, `server/tests/` |
