-- Upgrade existing JANORA v2, once. Keeps all users, listings and feed history.
begin;
create table public.community_requests (
 id uuid primary key default gen_random_uuid(),
 author_id uuid references public.profiles(id) on delete set null,
 kind text not null check(kind in ('community','civic')),
 category text not null check(category in ('Education support','Community events','Environmental awareness','Accessibility','Public cleanliness','Public facility concern','Other')),
 district text not null references public.districts(name),
 title text not null check(char_length(title) between 5 and 120),
 description text not null check(char_length(description) between 10 and 1500),
 source_language text not null check(source_language in ('en','si','ta')),
 status text not null default 'pending' check(status in ('pending','approved','rejected','withdrawn','resolved')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index community_requests_author_idx on public.community_requests(author_id,created_at desc);
create index community_requests_status_idx on public.community_requests(status,district,created_at desc);
alter table public.community_requests enable row level security;
revoke all on public.community_requests from public,anon,authenticated;
grant select on public.community_requests to authenticated;
-- Owners and moderators only; never expose author IDs via the public listing RPC.
create policy request_private_read on public.community_requests for select to authenticated
using ((author_id=auth.uid() and public.is_active()) or public.is_admin());
create function public.public_community_requests() returns table(id uuid,kind text,category text,district text,title text,description text,source_language text,created_at timestamptz)
language sql stable security definer set search_path=public,pg_temp as $$
 select r.id,r.kind,r.category,r.district,r.title,r.description,r.source_language,r.created_at
 from community_requests r where r.status='approved' and r.author_id is not null
 and exists(select 1 from profiles p where p.id=r.author_id and not p.suspended)
 order by r.created_at desc limit 500
$$;
create function public.submit_community_request(p_kind text,p_category text,p_district text,p_title text,p_description text,p_language text,p_confirm boolean)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare rid uuid;
begin
 if not public.is_active() or p_confirm is distinct from true then raise exception 'Active account and safety confirmation required'; end if;
 perform pg_advisory_xact_lock(hashtext(auth.uid()::text));
 if (select count(*) from community_requests where author_id=auth.uid() and created_at>now()-interval '24 hours')>=5 then raise exception 'Daily request limit reached'; end if;
 if (select count(*) from community_requests where author_id=auth.uid() and status='pending')>=5 then raise exception 'Please wait for review of your pending requests'; end if;
 if concat(p_title,' ',p_description) ~* '([[:alnum:]_.+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}|https?://|www\.|[+0-9][0-9 ()-]{7,}[0-9])' then raise exception 'Remove links, email addresses and phone numbers'; end if;
 insert into community_requests(author_id,kind,category,district,title,description,source_language)
 values(auth.uid(),p_kind,p_category,p_district,btrim(p_title),btrim(p_description),p_language) returning id into rid;
 return rid;
end $$;
create function public.review_community_request(p_id uuid,p_status text,p_confirm boolean)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not public.is_admin() then raise exception 'Administrator required'; end if;
 if p_status not in ('approved','rejected','resolved') then raise exception 'Invalid status'; end if;
 if p_status='approved' and p_confirm is distinct from true then raise exception 'Safety and privacy review required'; end if;
 update community_requests set status=p_status,updated_at=now() where id=p_id and status in ('pending','approved') and author_id is not null;
 if not found then raise exception 'Request not available for review'; end if;
 insert into audit_logs(actor_id,action,target_id) values(auth.uid(),'community_'||p_status,p_id);
end $$;
create function public.withdraw_community_request(p_id uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not public.is_active() then raise exception 'Active account required'; end if;
 update community_requests set status='withdrawn',updated_at=now() where id=p_id and author_id=auth.uid() and status in ('pending','approved');
 if not found then raise exception 'Request not available'; end if;
end $$;
revoke execute on function public.public_community_requests(),public.submit_community_request(text,text,text,text,text,text,boolean),public.review_community_request(uuid,text,boolean),public.withdraw_community_request(uuid) from public,anon,authenticated;
grant execute on function public.public_community_requests() to anon,authenticated;
grant execute on function public.submit_community_request(text,text,text,text,text,text,boolean),public.review_community_request(uuid,text,boolean),public.withdraw_community_request(uuid) to authenticated;

-- Preserve old imported records privately; display only authorized local request sources.
alter table public.external_items drop constraint external_items_provider_check;
alter table public.external_items add constraint external_items_provider_check check(provider in ('reliefweb','hdx','gov','osm','idealist','cityvoice','mankiwwa','sarvodaya','voicefoundation','vforce','localngo'));
drop policy external_read on public.external_items;
create policy external_read on public.external_items for select to anon,authenticated using (
 public.is_admin() or (status='approved' and (expires_at is null or expires_at>now()) and provider in ('cityvoice','mankiwwa','sarvodaya','voicefoundation','vforce','localngo')
 and kind in ('community_issue','volunteer') and district in (select name from districts))
);
-- Approval checkbox is enforced on the backend.
create function public.review_local_external_item(p_id uuid,p_status text,p_translations jsonb,p_confirm boolean)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if not public.is_admin() then raise exception 'Administrator required'; end if;
 if p_status='approved' and (p_confirm is distinct from true or not exists(select 1 from external_items where id=p_id and provider in ('cityvoice','mankiwwa','sarvodaya','voicefoundation','vforce','localngo') and kind in ('community_issue','volunteer') and district in (select name from districts))) then
 raise exception 'Confirmed local source permission and safety review required';
 end if;
 perform public.review_external_item(p_id,p_status,p_translations);
end $$;
revoke execute on function public.review_external_item(uuid,text,jsonb) from authenticated;
revoke execute on function public.review_local_external_item(uuid,text,jsonb,boolean) from public,anon,authenticated;
grant execute on function public.review_local_external_item(uuid,text,jsonb,boolean) to authenticated;
commit;
