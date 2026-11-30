import { query, closePool } from '../db.js';
import { env } from '../env.js';
import { hashPassword } from '../auth.js';
import { generatePassword, passwordProblem } from '../lib/passwords.js';

async function main() {
  const username = env.adminUsername.trim();
  if (!username) {
    console.error('Set ADMIN_USERNAME (and optionally ADMIN_PASSWORD) before running this script.');
    process.exit(1);
  }

  const generated = !env.adminPassword;
  const password = env.adminPassword || generatePassword(16);
  const problem = passwordProblem(password);
  if (problem) {
    console.error(problem);
    process.exit(1);
  }

  const existing = await query('select id, role from users where username = $1', [username]);
  if (existing.rows[0] && process.env.ADMIN_RESET !== '1') {
    console.log(`Administrator "${username}" already exists. Use ADMIN_RESET=1 to replace the password.`);
    await closePool();
    return;
  }

  const hash = await hashPassword(password);
  const forceChange = process.env.ADMIN_FORCE_CHANGE !== 'false';
  const email = (process.env.ADMIN_EMAIL || '').trim().toLowerCase() || null;

  let row;
  if (existing.rows[0]) {
    const result = await query(
      `update users
       set password_hash = $1, role = 'admin', is_active = true,
           must_change_password = $2, email = coalesce($3, email)
       where id = $4 returning *`,
      [hash, forceChange, email, existing.rows[0].id],
    );
    row = result.rows[0];
  } else {
    const result = await query(
      `insert into users (username, email, password_hash, role, is_active, must_change_password)
       values ($1, $2, $3, 'admin', true, $4) returning *`,
      [username, email, hash, forceChange],
    );
    row = result.rows[0];
  }

  console.log('Administrator provisioned.');
  console.log(`  username: ${row.username}`);
  if (generated) console.log(`  temporary password: ${password}`);
  else console.log('  password: the value supplied in ADMIN_PASSWORD');
  if (forceChange) console.log('  A password change is required on first sign-in.');
  await closePool();
}

main().catch(async (error) => {
  console.error('[seed-admin] failed', error);
  await closePool().catch(() => {});
  process.exit(1);
});
