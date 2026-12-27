-- Partner sharing 3.0: short codes, owner approval and end-to-end encryption.
--
-- What this server holds, and nothing else:
--   * who is linked to whom (random anonymous ids) and when;
--   * public keys, nonces and a commitment used to agree a key it never sees;
--   * one encrypted snapshot per link, and one encrypted reaction;
--   * the partner's typed first name, only until the owner answers.
--
-- It cannot read a snapshot, so it cannot filter one. The owner's phone removes
-- everything that is not shared before encrypting.
--
-- Standalone: works on an empty project or after 002 and 003. Safe to run twice.
-- Needs PostgreSQL 14 or later (date_bin).

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

-- ── Remove the 2.4 design ───────────────────────────────────────────────────
-- 002/003 stored readable health fields, let a code join without approval, and
-- had no attempt limit. Keeping those functions callable would keep all three
-- holes open, so they go, along with any readable snapshot still stored.
drop function if exists public.cc_partner_create_invite(jsonb);
drop function if exists public.cc_partner_accept_invite(text);
drop function if exists public.cc_partner_connections();
drop function if exists public.cc_partner_publish(uuid, jsonb, jsonb);
drop function if exists public.cc_partner_revoke(uuid);
drop function if exists public.cc_partner_disconnect(uuid);
drop function if exists public.cc_partner_connection_json(uuid);
drop function if exists public.cc_partner_filter(jsonb, jsonb);
drop function if exists public.cc_partner_validate_consent(jsonb);
drop table if exists public.cc_partner_snapshots;
drop table if exists public.cc_partner_invites;
drop table if exists public.cc_partner_links;

-- ── Private helpers ─────────────────────────────────────────────────────────
create schema if not exists cc_private;
revoke all on schema cc_private from public, anon, authenticated;

create table if not exists cc_private.secret (
  id boolean primary key default true check (id),
  pepper bytea not null default extensions.gen_random_bytes(32)
);
insert into cc_private.secret default values on conflict do nothing;

create table if not exists cc_private.attempts (
  bucket text not null,
  window_start timestamptz not null,
  n int not null default 1,
  primary key (bucket, window_start)
);

create table if not exists cc_private.links (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  -- The person asking to connect until the owner approves, the partner after.
  partner_id uuid references auth.users(id) on delete cascade,
  state text not null default 'invited'
    check (state in ('invited', 'requested', 'active', 'ended')),
  code_hash text unique,
  code_expires_at timestamptz,
  partner_name text check (char_length(partner_name) <= 40),
  owner_commitment text not null check (owner_commitment ~ '^[0-9a-f]{64}$'),
  owner_key text,
  owner_nonce text,
  partner_key text,
  partner_nonce text,
  paused boolean not null default false,
  revision bigint not null default 0,
  ciphertext text,
  published_at timestamptz,
  snapshot_expires_at timestamptz,
  reactions_allowed boolean not null default true,
  reaction_ciphertext text,
  reaction_seq bigint not null default 0,
  reaction_at timestamptz,
  created_at timestamptz not null default now(),
  requested_at timestamptz,
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '90 days'),
  check (partner_id is null or partner_id <> owner_id)
);
create index if not exists cc_links_owner on cc_private.links(owner_id);
create index if not exists cc_links_partner on cc_private.links(partner_id);
-- The schema is not exposed by the API and no role has a grant on it. RLS with
-- no policy is a second lock in case someone exposes it by mistake.
alter table cc_private.links enable row level security;
alter table cc_private.attempts enable row level security;
alter table cc_private.secret enable row level security;

-- Crockford base32: I and L read as 1, O reads as 0; anything else is ignored.
create or replace function cc_private.normalise(p text) returns text
  language sql immutable set search_path = '' as $$
  select translate(regexp_replace(upper(coalesce(p, '')), '[^0-9A-Z]', '', 'g'), 'ILO', '110')
$$;

-- Peppered, because 40 bits hashed plainly could be searched from a leaked table.
create or replace function cc_private.code_hash(p text) returns text
  language sql stable security definer set search_path = '' as $$
  select encode(extensions.hmac(convert_to(p, 'UTF8'),
    (select pepper from cc_private.secret), 'sha256'), 'hex')
$$;

-- Counts one attempt; true while the bucket is within its limit.
create or replace function cc_private.hit(p_bucket text, p_limit int, p_window interval)
  returns boolean language plpgsql security definer set search_path = '' as $$
declare v int;
begin
  insert into cc_private.attempts as a (bucket, window_start)
    values (p_bucket, date_bin(p_window, now(), timestamptz '2000-01-01'))
  on conflict (bucket, window_start) do update set n = a.n + 1
  returning n into v;
  return v <= p_limit;
end $$;

-- Null when no proxy header is present, rather than one bucket for everybody.
-- cf-connecting-ip is written by the edge; the first x-forwarded-for value may
-- be supplied by a client, so it is only the fallback. The per-user limit does
-- not depend on either.
create or replace function cc_private.ip_bucket() returns text
  language plpgsql stable security definer set search_path = '' as $$
declare h json; ip text;
begin
  begin
    h = nullif(current_setting('request.headers', true), '')::json;
  exception when others then return null;
  end;
  ip = nullif(btrim(coalesce(h->>'cf-connecting-ip',
    split_part(coalesce(h->>'x-forwarded-for', ''), ',', 1))), '');
  return case when ip is null then null else 'ip:' || cc_private.code_hash(ip) end;
end $$;

-- A 32-byte (or 16-byte) value as standard base64.
create or replace function cc_private.is_bytes(p text, p_length int) returns boolean
  language plpgsql immutable set search_path = '' as $$
begin
  return p is not null and p ~ '^[A-Za-z0-9+/]+={0,2}$'
    and octet_length(decode(p, 'base64')) = p_length;
exception when others then return false;
end $$;

-- Ends a link and removes everything it held. The empty row stays for a week so
-- the other phone learns that it ended.
create or replace function cc_private.end_link(p_id uuid) returns void
  language sql security definer set search_path = '' as $$
  update cc_private.links set state = 'ended', code_hash = null, code_expires_at = null,
    partner_name = null, owner_key = null, owner_nonce = null,
    partner_key = null, partner_nonce = null, ciphertext = null,
    published_at = null, snapshot_expires_at = null,
    reaction_ciphertext = null, reaction_at = null,
    revision = revision + 1, updated_at = now()
  where id = p_id and state <> 'ended'
$$;

create or replace function cc_private.cleanup() returns void
  language sql security definer set search_path = '' as $$
  delete from cc_private.attempts where window_start < now() - interval '2 days';
  update cc_private.links set ciphertext = null, published_at = null, snapshot_expires_at = null
    where snapshot_expires_at < now();
  update cc_private.links set reaction_ciphertext = null
    where reaction_at < now() - interval '7 days' and reaction_ciphertext is not null;
  delete from cc_private.links where
    (state = 'ended' and updated_at < now() - interval '7 days')
    or (state = 'invited' and code_expires_at < now())
    or (state = 'requested' and requested_at < now() - interval '3 days')
    or expires_at < now();
$$;

-- Everything one phone may know about one of its links. No user ids, ever.
create or replace function cc_private.link_json(l cc_private.links, p_uid uuid)
  returns jsonb language sql stable set search_path = '' as $$
  select case when l.owner_id = p_uid then
    jsonb_build_object('id', l.id, 'role', 'owner',
      'state', case when l.expires_at <= now() then 'ended'
        when l.state = 'invited' and l.code_expires_at <= now() then 'ended' else l.state end,
      'code_expires_at', l.code_expires_at, 'partner_name', l.partner_name,
      'partner_key', l.partner_key, 'partner_nonce', l.partner_nonce,
      'revealed', l.owner_key is not null,
      'paused', l.paused, 'revision', l.revision, 'published_at', l.published_at,
      'reactions_allowed', l.reactions_allowed,
      'reaction', l.reaction_ciphertext, 'reaction_seq', l.reaction_seq,
      'reaction_at', l.reaction_at, 'expires_at', l.expires_at)
  else
    jsonb_build_object('id', l.id, 'role', 'partner',
      'state', case when l.expires_at <= now() then 'ended' else l.state end,
      'owner_key', l.owner_key, 'owner_nonce', l.owner_nonce,
      'expires_at', l.expires_at)
    || case when l.state = 'active' and l.expires_at > now() then
      jsonb_build_object('revision', l.revision,
        'reactions_allowed', l.reactions_allowed,
        'ciphertext', case when l.snapshot_expires_at > now() then l.ciphertext end,
        'published_at', case when l.snapshot_expires_at > now() then l.published_at end)
    else '{}'::jsonb end
  end
$$;

-- ── Pairing ─────────────────────────────────────────────────────────────────

-- p_commitment is SHA-256 over the owner's public key and nonce, which are only
-- revealed after the other phone has sent its own.
create or replace function public.cc_partner_create_code(p_commitment text)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid = auth.uid(); v_id uuid; v_code text; b bytea; i int;
  a constant text = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  v_exp timestamptz = now() + interval '24 hours';
begin
  if uid is null then raise exception 'Sign in before creating a code'; end if;
  if p_commitment is null or p_commitment !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid key commitment';
  end if;
  if not cc_private.hit('create:' || uid, 10, interval '1 hour') then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  perform cc_private.cleanup();
  -- One owner at a time, so the limit below holds for two taps at once.
  perform pg_advisory_xact_lock(hashtextextended('cc_owner:' || uid, 0));
  -- A new code replaces every unused one.
  perform cc_private.end_link(id) from cc_private.links
    where owner_id = uid and state = 'invited';
  if (select count(*) from cc_private.links
      where owner_id = uid and state in ('requested', 'active')) >= 5 then
    return jsonb_build_object('status', 'too_many');
  end if;
  loop
    b = extensions.gen_random_bytes(8);
    v_code = '';
    -- 32 symbols, so the low five bits of a random byte are unbiased.
    for i in 0..7 loop
      v_code = v_code || substr(a, (get_byte(b, i) & 31) + 1, 1);
    end loop;
    begin
      insert into cc_private.links(owner_id, owner_commitment, code_hash, code_expires_at)
        values (uid, p_commitment, cc_private.code_hash(v_code), v_exp)
        returning id into v_id;
      exit;
    exception when unique_violation then null; -- the code exists: draw again
    end;
  end loop;
  return jsonb_build_object('status', 'ok', 'id', v_id, 'expires_at', v_exp,
    'code', substr(v_code, 1, 4) || '-' || substr(v_code, 5));
end $$;

-- A wrong code must return, never raise: an exception would roll back the
-- attempt counter and leave guessing unlimited.
create or replace function public.cc_partner_redeem_code(p_code text, p_name text default null)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid = auth.uid(); v text; ip text; l cc_private.links%rowtype;
  ok_user boolean; ok_ip boolean = true;
begin
  if uid is null then raise exception 'Sign in before connecting'; end if;
  ok_user = cc_private.hit('redeem:' || uid, 8, interval '1 hour');
  ip = cc_private.ip_bucket();
  if ip is not null then ok_ip = cc_private.hit(ip, 60, interval '1 hour'); end if;
  if not (ok_user and ok_ip) then return jsonb_build_object('status', 'rate_limited'); end if;
  v = cc_private.normalise(left(p_code, 64));
  if v !~ '^[0-9A-HJKMNP-TV-Z]{8}$' then return jsonb_build_object('status', 'invalid'); end if;
  select * into l from cc_private.links where code_hash = cc_private.code_hash(v) for update;
  -- One answer for unknown, used, cancelled and expired, so a guess learns nothing.
  if not found or l.state <> 'invited' or l.code_expires_at <= now() then
    return jsonb_build_object('status', 'invalid');
  end if;
  if l.owner_id = uid then return jsonb_build_object('status', 'own_code'); end if;
  update cc_private.links set state = 'requested', partner_id = uid, code_hash = null,
    code_expires_at = null, requested_at = now(), updated_at = now(),
    partner_name = nullif(left(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]]', '', 'g')), 40), '')
    where id = l.id;
  return jsonb_build_object('status', 'ok', 'id', l.id, 'commitment', l.owner_commitment);
end $$;

-- The joining phone sends its key only after it holds the owner's commitment.
create or replace function public.cc_partner_offer_key(p_link_id uuid, p_key text, p_nonce text)
  returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if not cc_private.is_bytes(p_key, 32) or not cc_private.is_bytes(p_nonce, 16) then
    raise exception 'Invalid key';
  end if;
  update cc_private.links set partner_key = p_key, partner_nonce = p_nonce, updated_at = now()
    where id = p_link_id and partner_id = auth.uid() and state = 'requested' and partner_key is null;
  if not found then raise exception 'This request is no longer open'; end if;
  return jsonb_build_object('status', 'ok');
end $$;

create or replace function public.cc_partner_reveal_key(p_link_id uuid, p_key text, p_nonce text)
  returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if not cc_private.is_bytes(p_key, 32) or not cc_private.is_bytes(p_nonce, 16) then
    raise exception 'Invalid key';
  end if;
  update cc_private.links set owner_key = p_key, owner_nonce = p_nonce, updated_at = now()
    where id = p_link_id and owner_id = auth.uid() and state = 'requested'
      and partner_key is not null and (owner_key is null or owner_key = p_key);
  if not found then raise exception 'This request is no longer open'; end if;
  return jsonb_build_object('status', 'ok');
end $$;

create or replace function public.cc_partner_respond(p_link_id uuid, p_approve boolean)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare l cc_private.links%rowtype;
begin
  select * into l from cc_private.links where id = p_link_id and owner_id = auth.uid() for update;
  if not found or l.state <> 'requested' then
    raise exception 'There is no request to answer';
  end if;
  if not coalesce(p_approve, false) then
    perform cc_private.end_link(l.id);
    return jsonb_build_object('status', 'ended');
  end if;
  if l.owner_key is null or l.partner_key is null then
    raise exception 'The phones have not exchanged keys yet';
  end if;
  -- Connecting the same person again replaces the older link.
  perform cc_private.end_link(o.id) from cc_private.links o
    where o.owner_id = l.owner_id and o.partner_id = l.partner_id
      and o.id <> l.id and o.state = 'active';
  -- The name has done its job; from here only the owner's phone keeps it.
  update cc_private.links set state = 'active', partner_name = null,
    expires_at = now() + interval '90 days', updated_at = now() where id = l.id;
  return jsonb_build_object('status', 'active');
end $$;

-- ── Sharing ─────────────────────────────────────────────────────────────────

create or replace function public.cc_partner_links()
  returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(cc_private.link_json(l, auth.uid()) order by l.created_at desc), '[]'::jsonb)
  from cc_private.links l
  where auth.uid() is not null and auth.uid() in (l.owner_id, l.partner_id)
$$;

-- Revisions only go up, so a slow older upload can never undo a pause.
create or replace function public.cc_partner_publish(p_link_id uuid, p_revision bigint, p_ciphertext text)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare l cc_private.links%rowtype;
begin
  if p_ciphertext is null or length(p_ciphertext) not between 40 and 24000
     or p_ciphertext !~ '^[A-Za-z0-9+/]+={0,2}$' then
    raise exception 'Invalid partner update';
  end if;
  select * into l from cc_private.links where id = p_link_id and owner_id = auth.uid() for update;
  if not found or l.state <> 'active' or l.expires_at <= now() then
    return jsonb_build_object('status', 'ended');
  end if;
  if p_revision is null or p_revision <= l.revision then
    return jsonb_build_object('status', 'stale', 'revision', l.revision);
  end if;
  if not cc_private.hit('publish:' || l.id, 240, interval '1 hour') then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  update cc_private.links set ciphertext = p_ciphertext, revision = p_revision, paused = false,
    published_at = now(), snapshot_expires_at = now() + interval '35 days',
    -- Use keeps a pairing alive; an abandoned one still ends after 90 days.
    expires_at = now() + interval '90 days', updated_at = now()
    where id = l.id;
  return jsonb_build_object('status', 'ok', 'revision', p_revision);
end $$;

-- Pause withdraws what is already stored and keeps the pairing. The partner is
-- not told that it was paused, only that there is no update.
create or replace function public.cc_partner_pause(p_link_id uuid)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare v bigint;
begin
  update cc_private.links set ciphertext = null, published_at = null, snapshot_expires_at = null,
    paused = true, revision = revision + 1, updated_at = now()
    where id = p_link_id and owner_id = auth.uid() and state = 'active'
    returning revision into v;
  if not found then return jsonb_build_object('status', 'ended'); end if;
  return jsonb_build_object('status', 'paused', 'revision', v);
end $$;

-- Either side ends it. Same answer whether or not it existed, so a retry after
-- a lost reply succeeds and a stranger learns nothing.
create or replace function public.cc_partner_unlink(p_link_id uuid)
  returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform cc_private.end_link(id) from cc_private.links
    where id = p_link_id and auth.uid() in (owner_id, partner_id);
  return jsonb_build_object('status', 'ended');
end $$;

create or replace function public.cc_partner_react(p_link_id uuid, p_seq bigint, p_ciphertext text)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare l cc_private.links%rowtype;
begin
  if p_ciphertext is null or length(p_ciphertext) not between 40 and 400
     or p_ciphertext !~ '^[A-Za-z0-9+/]+={0,2}$' then
    raise exception 'Invalid message';
  end if;
  select * into l from cc_private.links where id = p_link_id and partner_id = auth.uid() for update;
  if not found or l.state <> 'active' or l.expires_at <= now() then
    return jsonb_build_object('status', 'ended');
  end if;
  if not l.reactions_allowed then return jsonb_build_object('status', 'off'); end if;
  if p_seq is null or p_seq <= l.reaction_seq then return jsonb_build_object('status', 'stale'); end if;
  if not cc_private.hit('react:' || l.id, 5, interval '1 day') then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  update cc_private.links set reaction_ciphertext = p_ciphertext, reaction_seq = p_seq,
    reaction_at = now(), updated_at = now() where id = l.id;
  return jsonb_build_object('status', 'ok');
end $$;

create or replace function public.cc_partner_allow_reactions(p_link_id uuid, p_allowed boolean)
  returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  update cc_private.links set reactions_allowed = coalesce(p_allowed, false),
    reaction_ciphertext = case when p_allowed then reaction_ciphertext end, updated_at = now()
    where id = p_link_id and owner_id = auth.uid() and state = 'active';
  return jsonb_build_object('status', case when found then 'ok' else 'ended' end);
end $$;

-- Erase: every link in either direction, then the anonymous identity itself.
create or replace function public.cc_partner_delete_me()
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid = auth.uid();
begin
  if uid is null then raise exception 'Sign in first'; end if;
  delete from cc_private.links where uid in (owner_id, partner_id);
  delete from cc_private.attempts where bucket = 'create:' || uid;
  -- Never a named account, should this project ever hold one.
  delete from auth.users where id = uid and is_anonymous;
  return jsonb_build_object('status', 'deleted');
end $$;

-- ── Grants ──────────────────────────────────────────────────────────────────
revoke all on all tables in schema cc_private from public, anon, authenticated;
revoke execute on all functions in schema cc_private from public, anon, authenticated;
do $$
declare f regprocedure;
begin
  foreach f in array array[
    'public.cc_partner_create_code(text)', 'public.cc_partner_redeem_code(text,text)',
    'public.cc_partner_offer_key(uuid,text,text)', 'public.cc_partner_reveal_key(uuid,text,text)',
    'public.cc_partner_respond(uuid,boolean)', 'public.cc_partner_links()',
    'public.cc_partner_publish(uuid,bigint,text)', 'public.cc_partner_pause(uuid)',
    'public.cc_partner_unlink(uuid)', 'public.cc_partner_react(uuid,bigint,text)',
    'public.cc_partner_allow_reactions(uuid,boolean)', 'public.cc_partner_delete_me()'
  ]::regprocedure[] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

-- Daily cleanup where pg_cron is enabled. Creating a code also cleans up, so a
-- project without pg_cron still sheds old rows.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('cc-partner-cleanup', '17 3 * * *', 'select cc_private.cleanup()');
  end if;
end $$;
