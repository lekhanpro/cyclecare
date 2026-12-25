// TEST ONLY. An in-memory PostgreSQL (PGlite) with the parts of Supabase the
// partner migrations rely on: the API roles, auth.users, auth.uid() and the
// default grants that make a forgotten REVOKE a real hole.
import {PGlite} from '@electric-sql/pglite';
import {pgcrypto} from '@electric-sql/pglite/contrib/pgcrypto';
import {readFileSync, readdirSync} from 'node:fs';

const folder = new URL('../../../supabase/migrations/', import.meta.url);

/** Every deployable migration, in the order the Supabase CLI applies them. */
export const migrations = readdirSync(folder)
  .filter((name) => name.endsWith('.sql'))
  .sort();

export const migrationSql = (name) => readFileSync(new URL(name, folder), 'utf8');

export async function createDatabase({apply = migrations} = {}) {
  const db = await PGlite.create({extensions: {pgcrypto}});
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema auth; create schema extensions;
    create table auth.users(id uuid primary key default gen_random_uuid(),
      is_anonymous boolean not null default true, created_at timestamptz not null default now());
    create function auth.uid() returns uuid language sql stable as
      $$select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid$$;
    grant usage on schema auth, public to anon, authenticated;
    grant execute on function auth.uid() to anon, authenticated;
    alter default privileges in schema public grant all on tables to anon, authenticated;
    alter default privileges in schema public grant execute on functions to anon, authenticated;`);
  for (const name of apply) await db.exec(migrationSql(name));
  return db;
}

export async function addUser(db, {anonymous = true} = {}) {
  const {rows} = await db.query(
    'insert into auth.users(is_anonymous) values ($1) returning id', [anonymous]);
  return rows[0].id;
}

/**
 * Runs `work` the way PostgREST runs a request: one transaction, as the API
 * role, with the caller's claims and headers. An error rolls everything back.
 */
export async function asCaller(db, {uid = null, headers = {}}, work) {
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [uid ?? '']);
    await tx.query("select set_config('request.headers', $1, true)", [JSON.stringify(headers)]);
    await tx.exec(`set local role ${uid ? 'authenticated' : 'anon'}`);
    return work(tx);
  });
}

/** Calls a public function by name with named arguments. */
export async function rpc(db, caller, name, args = {}) {
  if (!/^[a-z_]+$/.test(name)) throw Object.assign(new Error('Unknown function'), {code: 'PGRST202'});
  const {rows: found} = await db.query(
    `select p.proargnames as names, p.prorettype = 'void'::regtype as is_void,
       array(select format_type(t, null) from unnest(p.proargtypes) with ordinality u(t, n) order by n) as types
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = $1`, [name]);
  if (!found.length) throw Object.assign(new Error('Unknown function'), {code: 'PGRST202'});
  const {names, types, is_void: isVoid} = found[0];
  const keys = Object.keys(args);
  if (keys.some((k) => !(names ?? []).includes(k))) {
    throw Object.assign(new Error('Unknown argument'), {code: 'PGRST202'});
  }
  const list = keys.map((k, i) => `${k} => $${i + 1}::text::${types[names.indexOf(k)]}`).join(', ');
  const values = keys.map((k) => args[k] === null ? null
    : typeof args[k] === 'object' ? JSON.stringify(args[k]) : String(args[k]));
  const result = await asCaller(db, caller, (tx) =>
    tx.query(`select public.${name}(${list}) as result`, values));
  return {isVoid, value: result.rows[0].result};
}
