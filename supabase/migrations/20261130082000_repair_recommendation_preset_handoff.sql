-- Ensure an accepted recommendation is actually published into the shared preset
-- catalogue consumed by Website Load and Proxy. Also backfill recommendations
-- accepted before this handoff was added.

create or replace function public.admin_accept_website_recommendation(p_recommendation_id bigint, p_section text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  rec public.website_recommendations%rowtype;
  preset_category text;
  preset_label text;
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'admin access required' using errcode = '42501';
  end if;

  preset_category := case p_section
    when '🎮 Games' then 'Games'
    when '🎬 Movies & Misc' then 'Movies & Misc'
    when '🔗 Proxies' then 'Proxies'
    when 'My own creations!' then 'My own creations!'
    when 'Working Proxies' then 'Working Proxies'
    when 'Scratch' then 'Scratch'
    else null
  end;
  if preset_category is null then
    raise exception 'invalid recommendation section';
  end if;

  select * into rec
  from public.website_recommendations
  where id = p_recommendation_id
  for update;
  if not found or rec.status = 'declined' then
    raise exception 'recommendation not found or declined';
  end if;

  preset_label := left(
    coalesce(
      nullif(regexp_replace(split_part(regexp_replace(rec.website_url, '^https?://', '', 'i'), '/', 1), '^www\.', '', 'i'), ''),
      'Recommended website'
    ),
    80
  );

  insert into public.shared_website_presets
    (label, website_url, category, created_by, added_from, is_active, updated_at)
  values
    (preset_label, rec.website_url, preset_category, auth.uid(), 'website-load-recommendation', true, now())
  on conflict (website_url) do update
    set label = excluded.label,
        category = excluded.category,
        added_from = 'website-load-recommendation',
        is_active = true,
        updated_at = now();

  update public.website_recommendations
     set status = 'added', section = p_section
   where id = p_recommendation_id;
end;
$$;

insert into public.shared_website_presets
  (label, website_url, category, created_by, added_from, is_active, updated_at)
select
  left(coalesce(nullif(regexp_replace(split_part(regexp_replace(r.website_url, '^https?://', '', 'i'), '/', 1), '^www\.', '', 'i'), ''), 'Recommended website'), 80),
  r.website_url,
  case r.section
    when '🎮 Games' then 'Games'
    when '🎬 Movies & Misc' then 'Movies & Misc'
    when '🔗 Proxies' then 'Proxies'
    when 'My own creations!' then 'My own creations!'
    when 'Working Proxies' then 'Working Proxies'
    when 'Scratch' then 'Scratch'
  end,
  r.user_id,
  'website-load-recommendation',
  true,
  now()
from public.website_recommendations r
where r.status = 'added'
  and r.section in ('🎮 Games','🎬 Movies & Misc','🔗 Proxies','My own creations!','Working Proxies','Scratch')
on conflict (website_url) do update
  set label = excluded.label,
      category = excluded.category,
      added_from = 'website-load-recommendation',
      is_active = true,
      updated_at = now();
