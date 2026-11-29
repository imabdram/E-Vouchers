// A supervisor with no outlet must still get a region from v_my_profile.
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
  '../scripts/schema_v15_region_management.sql',
  '../scripts/schema_v16_sim_reports.sql',
  '../scripts/schema_v17_profile_region.sql',
]) {
  await db.exec(readFileSync(f, 'utf8'));
}

const region = (await db.query(`select id, name from public.regions order by name limit 1`)).rows[0];

const authId = (await db.query(`insert into auth.users (email) values ('bari@sim.local') returning id`)).rows[0].id;
await db.query(
  `insert into public.users (auth_user_id, username, full_name, role, outlet_id, region_id)
   values ($1,'bari','Bari Sup','supervisor', null, $2)`,
  [authId, region.id],
);

await db.exec(`select set_config('request.jwt.claim.sub', '${authId}', false)`);
await db.exec('set role authenticated');
const profile = (await db.query(`select * from public.v_my_profile`)).rows[0];
await db.exec('reset role');

const checks = [];
const ok = (n, c, d = '') => checks.push({ name: n, pass: !!c, detail: d });

ok('profile row resolves', !!profile, 'no row');
ok('region_id is present for an outlet-less supervisor', profile?.region_id === region.id,
   JSON.stringify({ got: profile?.region_id, want: region.id }));
ok('region_name is present', profile?.region_name === region.name,
   JSON.stringify({ got: profile?.region_name }));
ok('outlet stays empty (supervisors have none)', profile?.outlet_id === null,
   JSON.stringify({ got: profile?.outlet_id }));

console.log('');
let pass = 0;
for (const c of checks) {
  console.log(`${c.pass ? 'PASS' : 'FAIL'}  ${c.name}${c.pass ? '' : '\n        ' + c.detail}`);
  if (c.pass) pass++;
}
console.log(`\n${pass}/${checks.length} profile checks passed`);
await db.close();
process.exit(pass === checks.length ? 0 : 1);
