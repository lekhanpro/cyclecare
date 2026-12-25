# Partner database tests

```sh
npm ci --prefix test/backend/partner-db
node test/backend/partner-db/validate.mjs
```

- `validate.mjs` runs every file in `supabase/migrations`, in order, on an in-memory PostgreSQL (PGlite) with the real pgcrypto. Then it attacks the result: a stranger, a reused code, one's own code, guessing, expiry, pausing, stale uploads, and calls without a session.
- `dev-server.mjs` serves the same database over HTTP the way GoTrue and PostgREST do, for two emulators and for `test/integration/partner_end_to_end_test.dart`. **Test only.**
- `database.mjs` is shared by both. It adds Supabase's default grants, so a missing `revoke` fails here too.

Nothing here contacts a Supabase project. It does not test GoTrue itself, real proxy headers, pg_cron, or requests running at the same moment.
