begin;
create table public.external_items (
 id uuid primary key default gen_random_uuid(),
 provider text not null check(provider in ('reliefweb','hdx','gov','osm','idealist','cityvoice','mankiwwa')),
 provider_id text not null check(length(provider_id) between 1 and 300),
 kind text not null check(kind in ('volunteer','community_issue','humanitarian','dataset','directory')),
 title text not null check(length(title) between 1 and 300),
 summary text not null default '' check(length(summary)<=1500),
 source_url text not null check(source_url ~ '^https://'),
 district text not null default '' check(length(district)<=100),
 source_language text not null default 'en' check(source_language in ('en','si','ta')),
 translations jsonb not null default '{}',
 published_at timestamptz,
 expires_at timestamptz,
 status text not null default 'pending' check(status in ('pending','approved','rejected','archived')),
 last_seen timestamptz not null default now(),
 unique(provider,provider_id)
);
create table public.feed_runs(id bigint generated always as identity primary key, provider text not null, succeeded boolean not null, item_count integer not null default 0, message text not null default '', created_at timestamptz not null default now());
alter table public.external_items enable row level security;
alter table public.feed_runs enable row level security;
revoke all on public.external_items,public.feed_runs from public,anon,authenticated;
grant select on public.external_items to anon,authenticated;
grant select on public.feed_runs to authenticated;
grant insert on public.feed_runs to service_role;
grant usage,select on sequence public.feed_runs_id_seq to service_role;
create policy external_read on public.external_items for select to anon,authenticated using ((status='approved' and (expires_at is null or expires_at>now())) or public.is_admin());
create policy runs_admin on public.feed_runs for select to authenticated using(public.is_admin());
create function public.import_external_items(p_items jsonb) returns integer language plpgsql security definer set search_path=public,pg_temp as $$
declare x jsonb; n int:=0;
begin
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)>200 then raise exception 'Invalid import batch'; end if;
 for x in select value from jsonb_array_elements(p_items) loop
 insert into external_items(provider,provider_id,kind,title,summary,source_url,district,source_language,published_at,expires_at,status)
 values(x->>'provider',x->>'provider_id',x->>'kind',x->>'title',coalesce(x->>'summary',''),x->>'source_url',coalesce(x->>'district',''),coalesce(x->>'source_language','en'),(x->>'published_at')::timestamptz,(x->>'expires_at')::timestamptz,case when x->>'closed'='true' then 'archived' else 'pending' end)
 on conflict(provider,provider_id) do update set kind=excluded.kind,title=excluded.title,summary=excluded.summary,source_url=excluded.source_url,district=excluded.district,source_language=excluded.source_language,published_at=excluded.published_at,expires_at=excluded.expires_at,last_seen=now(),
 status=case when excluded.status='archived' then 'archived' when (external_items.kind,external_items.title,external_items.summary,external_items.source_url,external_items.district,external_items.source_language,external_items.expires_at) is distinct from (excluded.kind,excluded.title,excluded.summary,excluded.source_url,excluded.district,excluded.source_language,excluded.expires_at) then 'pending' else external_items.status end,
 translations=case when (external_items.title,external_items.summary,external_items.source_language) is distinct from (excluded.title,excluded.summary,excluded.source_language) then '{}'::jsonb else external_items.translations end;
 n:=n+1;
 end loop; return n;
end $$;
create function public.review_external_item(p_id uuid,p_status text,p_translations jsonb default null) returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not public.is_admin() then raise exception 'Administrator required'; end if;
 if p_status not in ('approved','rejected','archived','pending') then raise exception 'Invalid status'; end if;
 if p_translations is not null and (jsonb_typeof(p_translations)<>'object' or length(p_translations::text)>16000) then raise exception 'Invalid translations'; end if;
 update external_items set status=p_status,translations=coalesce(p_translations,translations) where id=p_id;
 if not found then raise exception 'Item not found'; end if;
 insert into audit_logs(actor_id,action,target_id) values(auth.uid(),'external_'||p_status,p_id);
end $$;
revoke execute on function public.import_external_items(jsonb),public.review_external_item(uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.import_external_items(jsonb) to service_role;
grant execute on function public.review_external_item(uuid,text,jsonb) to authenticated;
alter table public.opportunities add column content_language text not null default 'en' check(content_language in ('en','si','ta'));
alter table public.opportunities add column translations jsonb not null default '{}';
create function public.save_localized_opportunity(p_id uuid,p_data jsonb,p_status text,p_language text,p_translations jsonb) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare result uuid;
begin
 if p_language not in ('en','si','ta') or jsonb_typeof(p_translations)<>'object' or length(p_translations::text)>45000 then raise exception 'Invalid listing translations'; end if;
 result:=public.save_opportunity(p_id,p_data,p_status);
 update opportunities set content_language=p_language,translations=p_translations where id=result;
 return result;
end $$;
revoke execute on function public.save_localized_opportunity(uuid,jsonb,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.save_localized_opportunity(uuid,jsonb,text,text,jsonb) to authenticated;
commit;
