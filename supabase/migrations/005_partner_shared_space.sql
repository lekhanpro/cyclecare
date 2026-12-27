-- Partner sharing 3.2: the partner's one encrypted reply may be as large as the
-- owner's update, so a couple can share small things in both directions.
--
-- No new table and no new column. The reply slot of 004 is used as it is. The
-- server still holds one opaque message per direction and cannot tell a phrase
-- from a list. Run after 004. Safe to run twice.

create or replace function public.cc_partner_react(p_link_id uuid, p_seq bigint, p_ciphertext text)
  returns jsonb language plpgsql security definer set search_path = '' as $$
declare l cc_private.links%rowtype;
begin
  -- The same bounds as cc_partner_publish.
  if p_ciphertext is null or length(p_ciphertext) not between 40 and 24000
     or p_ciphertext !~ '^[A-Za-z0-9+/]+={0,2}$' then
    raise exception 'Invalid message';
  end if;
  select * into l from cc_private.links where id = p_link_id and partner_id = auth.uid() for update;
  if not found or l.state <> 'active' or l.expires_at <= now() then
    return jsonb_build_object('status', 'ended');
  end if;
  if not l.reactions_allowed then return jsonb_build_object('status', 'off'); end if;
  if p_seq is null or p_seq <= l.reaction_seq then
    return jsonb_build_object('status', 'stale', 'seq', l.reaction_seq);
  end if;
  -- A new bucket name: 004 counted 'react:' in windows of a day, and the hour
  -- after midnight would share its row.
  if not cc_private.hit('reply:' || l.id, 60, interval '1 hour') then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  update cc_private.links set reaction_ciphertext = p_ciphertext, reaction_seq = p_seq,
    reaction_at = now(), updated_at = now() where id = l.id;
  return jsonb_build_object('status', 'ok', 'seq', p_seq);
end $$;

-- As in 004, but a reply lives as long as an update: 35 days instead of 7.
-- The owner may open the app after more than a week.
create or replace function cc_private.cleanup() returns void
  language sql security definer set search_path = '' as $$
  delete from cc_private.attempts where window_start < now() - interval '2 days';
  update cc_private.links set ciphertext = null, published_at = null, snapshot_expires_at = null
    where snapshot_expires_at < now();
  update cc_private.links set reaction_ciphertext = null
    where reaction_at < now() - interval '35 days' and reaction_ciphertext is not null;
  delete from cc_private.links where
    (state = 'ended' and updated_at < now() - interval '7 days')
    or (state = 'invited' and code_expires_at < now())
    or (state = 'requested' and requested_at < now() - interval '3 days')
    or expires_at < now();
$$;

revoke all on function cc_private.cleanup() from public, anon, authenticated;
revoke execute on function public.cc_partner_react(uuid, bigint, text) from public, anon, authenticated;
grant execute on function public.cc_partner_react(uuid, bigint, text) to authenticated;
