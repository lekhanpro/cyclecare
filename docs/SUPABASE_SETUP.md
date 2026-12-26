# Partner server setup

CycleCare needs a server for one thing only: live partner sharing. Tracking, reminders, insights and one-off partner snapshots work without it. A build without a server hides live sharing.

The server is a Supabase project. Only its owner can do these steps; nothing in this repository deploys anything.

## 1. Create the project

Use a project for this purpose alone, on a paid plan if the app is public. Supabase [pauses free projects](https://supabase.com/docs/guides/platform/free-project-pausing) after a quiet week.

## 2. Turn on anonymous sign-in

Authentication > Sign In / Providers > Allow anonymous sign-ins. The app makes an anonymous identity the first time somebody creates or enters a code, never before. No email, phone number or password is asked for.

Leave the default limit of 30 anonymous sign-ins an hour per address in place. Add CAPTCHA only if it is abused, because the app has no screen for one.

## 3. Apply the migrations

```sh
supabase login
supabase link --project-ref <project-ref>
supabase db push
```

This applies `002`, `003`, `004` and `005`, in that order.

- `004_partner_private_pairing.sql` is the design. It works on an empty project too.
- `005_partner_shared_space.sql` replaces two functions of `004`: the partner's reply may be as large as the owner's update, 60 an hour, and is kept 35 days. It adds no table and no column. The shared space needs it. On a project without it the fixed phrases work and the space stays closed; the app tries again once a day.
- Do not run `004` again without running `005` after it. It would bring the small reply back.
- `004` **deletes every 2.4 link, invitation and snapshot**. Those snapshots were readable by the server, and those links could be joined without approval. People who paired in 2.4 pair again.
- **Do not deploy `001`.** It is in `supabase/archive` so that `db push` cannot apply it. It creates 15 health tables that the app never used and that any signed-in user could write to.
- If an earlier project already has the `001` tables, check that they are empty and drop them.

## 4. Schedule the cleanup

Enable the `pg_cron` extension **before** applying `004` and it schedules itself daily. If you enable it later, run:

```sql
select cron.schedule('cc-partner-cleanup', '17 3 * * *', 'select cc_private.cleanup()');
```

Creating a code also cleans up, so the schedule matters mostly for quiet projects.

## 5. Build the app with the address and public key

```sh
flutter build apk --release \
  --dart-define=PARTNER_URL=https://<project-ref>.supabase.co \
  --dart-define=PARTNER_KEY=<publishable-key>
```

Both are public values and ship inside the app. Use the publishable (or legacy anon) key. The app refuses to use a secret or service-role key, and such a key must never be in a build.

Leave either one out and the app offers one-off snapshots only.

## 6. Check it before release

Run the automated checks in `test/backend/partner-db`, then the two-phone checks in [connection-setup.md](partner/connection-setup.md) against the real project. The automated checks use an in-memory PostgreSQL, not Supabase.

## Edge functions

None are needed. `supabase/functions/partner-sync` only answers 410. Deploy it if the 2.x version of that function was ever deployed, so the old one stops answering. If `send-push` was ever deployed, delete it.
