// A sales rep without a team leader must be refused, and a leader must be valid.
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';

const db = await PGlite.create();
await db.exec(`
  create role anon nologin; create role authenticated nologin;
  create role service_role nologin bypassrls;
  create schema if not exists auth;
  create table auth.users (id uuid primary key default gen_random_uuid(), email text unique, confirmation_token text not null default '');
  create or replace function auth.uid() returns uuid language sql stable
  as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid; $$;
  grant usage on schema public, auth to anon, authenticated, service_role;
`);

for (const f of [
  '../scripts/schema_v2_greenfield.sql',
  '../scripts/seed_v2.sql',
  '../scripts/schema_v5_login_only.sql',
  '../scripts/schema_v10_vouchers.sql',
  '../scripts/schema_v11_supervisor_region.sql',
  '../scripts/schema_v12_region_scope.sql',
  '../scripts/schema_v13_user_region.sql',
  '../scripts/schema_v18_require_team_leader.sql',
]) {
  await db.exec(readFileSync(f, 'utf8'));
}

const outlet = (await db.query(`select id from public.outlets order by name limit 1`)).rows[0].id;

async function mkUser(username, role, outletId, leaderId = null) {
  const authId = (await db.query(`insert into auth.users (email) values ($1) returning id`,
    [`${username}@sim.local`])).rows[0].id;
  const id = (await db.query(`
    insert into public.users (auth_user_id, username, full_name, role, outlet_id, team_leader_id)
    values ($1,$2,$3,$4,$5,$6) returning id
  `, [authId, username, username, role, outletId, leaderId])).rows[0].id;
  return { id, authId };
}

const checks = [];
const ok = (n, c, d = '') => checks.push({ name: n, pass: !!c, detail: d });

const leader = await mkUser('lead', 'team_leader', outlet);

// 1. rep without a leader is refused
let message = '';
try {
  await mkUser('rep_no_leader', 'sales_rep', outlet);
} catch (e) {
  message = String(e.message);
}
ok('a sales rep without a team leader is refused', /team leader/i.test(message), message);

// 2. rep with a leader is accepted
let accepted = true;
try {
  await mkUser('rep_ok', 'sales_rep', outlet, leader.id);
} catch (e) {
  accepted = false;
  message = String(e.message);
}
ok('a sales rep with a team leader is accepted', accepted, message);

// 3. pointing at a non-leader is refused
const anotherRep = (await db.query(`select id from public.users where username = 'rep_ok'`)).rows[0].id;
message = '';
try {
  await mkUser('rep_bad_leader', 'sales_rep', outlet, anotherRep);
} catch (e) {
  message = String(e.message);
}
ok('a rep cannot point at another rep as leader', /not a team leader/i.test(message), message);

// 4. a disabled leader is refused
await db.query(`update public.users set active = false where id = $1`, [leader.id]);
message = '';
try {
  await mkUser('rep_disabled_leader', 'sales_rep', outlet, leader.id);
} catch (e) {
  message = String(e.message);
}
ok('a disabled team leader is refused', /disabled/i.test(message), message);

// 5. team leaders and supervisors are unaffected
let othersOk = true;
try {
  await db.query(`update public.users set team_leader_id = null where username in ('lead')`);
} catch (e) {
  othersOk = false;
}
ok('team leaders may have no leader themselves', othersOk);

console.log('');
let pass = 0;
for (const c of checks) {
  console.log(`${c.pass ? 'PASS' : 'FAIL'}  ${c.name}${c.pass ? '' : '\n        ' + c.detail}`);
  if (c.pass) pass++;
}
console.log(`\n${pass}/${checks.length} team-leader checks passed`);
await db.close();
process.exit(pass === checks.length ? 0 : 1);
