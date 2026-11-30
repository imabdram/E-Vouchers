-- Multi-user E-Voucher system: initial schema.
-- Safe to run once; the migration runner records applied versions.

create extension if not exists citext;
create extension if not exists pgcrypto;

create table if not exists users (
  id uuid primary key default gen_random_uuid(),
  username citext not null unique,
  email citext,
  password_hash text not null,
  role text not null default 'user' check (role in ('admin', 'user')),
  is_active boolean not null default true,
  must_change_password boolean not null default true,
  created_at timestamptz not null default now(),
  last_login_at timestamptz,
  created_by uuid references users(id) on delete set null
);

create unique index if not exists users_email_key on users (email) where email is not null;
create index if not exists users_role_idx on users (role);
create index if not exists users_active_idx on users (is_active);

create table if not exists sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  token_hash text not null unique,
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  user_agent text,
  ip inet
);

create index if not exists sessions_user_idx on sessions (user_id);
create index if not exists sessions_expiry_idx on sessions (expires_at);

create table if not exists password_reset_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  token_hash text not null unique,
  expires_at timestamptz not null,
  used_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists reset_user_idx on password_reset_tokens (user_id);
create index if not exists reset_expiry_idx on password_reset_tokens (expires_at);

create table if not exists transaction_types (
  code text primary key,
  label text not null
);

insert into transaction_types (code, label) values
  ('evoucher', 'E-voucher received'),
  ('sale', 'Airtime sale')
on conflict (code) do update set label = excluded.label;

create table if not exists transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete restrict,
  kind text not null references transaction_types(code),
  external_id text not null,
  transaction_ref text,
  amount numeric(14, 2) not null check (amount >= 0),
  occurred_at timestamptz not null,
  customer text,
  customer_name text,
  raw_message text,
  source text not null default 'sms' check (source in ('sms', 'statement', 'manual')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint transactions_external_key unique (user_id, kind, external_id)
);

create unique index if not exists transactions_ref_key
  on transactions (user_id, kind, transaction_ref)
  where transaction_ref is not null and transaction_ref <> '';

create index if not exists transactions_user_time_idx
  on transactions (user_id, occurred_at desc);
create index if not exists transactions_time_idx
  on transactions (occurred_at desc);
create index if not exists transactions_kind_time_idx
  on transactions (kind, occurred_at desc);

create table if not exists audit_logs (
  id bigserial primary key,
  actor_id uuid references users(id) on delete set null,
  action text not null,
  target_user_id uuid,
  detail jsonb,
  created_at timestamptz not null default now()
);

create index if not exists audit_created_idx on audit_logs (created_at desc);
create index if not exists audit_actor_idx on audit_logs (actor_id);
