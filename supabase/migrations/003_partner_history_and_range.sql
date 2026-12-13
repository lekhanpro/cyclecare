-- Partner sharing v2: the period estimate travels as a range ('ne'/'nl') and
-- the owner can share recorded periods inside a chosen history window
-- ('history' -> 'hp'). Additive: older clients never send the new keys and
-- older consents never list 'history', so existing links behave as before.
-- Private fields (intimacy, tests, daily notes) still have no consent name and
-- are stripped here even from a modified client.
create or replace function public.cc_partner_filter(p_snapshot jsonb,p_consent jsonb)
 returns jsonb language plpgsql immutable set search_path='' as $$
declare output jsonb; f text; k text; keys text[];
begin
 output=jsonb_build_object('c',p_snapshot->'c','x',p_snapshot->'x');
 if coalesce((p_consent->>'automatic_updates')::boolean,false)=false then return output;end if;
 for f in select jsonb_array_elements_text(coalesce(p_consent->'fields','[]')) loop
  if not coalesce((p_consent->>'home')::boolean,false) and
     (not coalesce((p_consent->>'calendar')::boolean,false) or
      not(f=any(array['next_period','history','fertile','ovulation','pms']))) then
   continue;
  end if;
  keys=case f when 'name' then array['n'] when 'phase' then array['ph','cd']
   when 'next_period' then array['np','dl','ne','nl'] when 'history' then array['hp']
   when 'mood' then array['m']
   when 'symptoms' then array['s'] when 'pain' then array['p']
   when 'fertile' then array['fs','fe'] when 'ovulation' then array['ov']
   when 'pms' then array['ps','pe'] when 'support_tip' then array['t']
   when 'note' then array['no'] else array[]::text[] end;
  foreach k in array keys loop
   if p_snapshot ? k then output=output||jsonb_build_object(k,p_snapshot->k);end if;
  end loop;
 end loop;
 return output;
end $$;
create or replace function public.cc_partner_validate_consent(p jsonb)
 returns jsonb language plpgsql immutable set search_path='' as $$
declare f text;
begin
 if jsonb_typeof(p) is distinct from 'object' or jsonb_typeof(p->'fields') is distinct from 'array'
   or jsonb_typeof(p->'home') is distinct from 'boolean' or jsonb_typeof(p->'calendar') is distinct from 'boolean'
   or jsonb_typeof(p->'automatic_updates') is distinct from 'boolean' then raise exception 'Invalid sharing permissions';end if;
 for f in select jsonb_array_elements_text(p->'fields') loop
  if not(f=any(array['name','phase','next_period','history','mood','symptoms','pain','fertile','ovulation','pms','support_tip','note']))then raise exception 'Unknown sharing field';end if;
 end loop;
 return jsonb_build_object('fields',p->'fields','home',p->'home','calendar',p->'calendar','automatic_updates',p->'automatic_updates');
end $$;
