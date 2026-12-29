-- JANORA: run once in a NEW Supabase project using SQL Editor.
-- No seed accounts, no sample listings, no credentials.
begin;

create table public.districts (
  name text primary key
);
insert into public.districts(name) values
('Ampara'),('Anuradhapura'),('Badulla'),('Batticaloa'),('Colombo'),('Galle'),('Gampaha'),('Hambantota'),('Jaffna'),('Kalutara'),('Kandy'),('Kegalle'),('Kilinochchi'),('Kurunegala'),('Mannar'),('Matale'),('Matara'),('Monaragala'),('Mullaitivu'),('Nuwara Eliya'),('Polonnaruwa'),('Puttalam'),('Ratnapura'),('Trincomalee'),('Vavuniya');

create table public.categories (
  name text primary key
);
insert into public.categories(name) values
('Environment'),('Education'),('Community'),('Elderly care'),('Animal welfare'),('Health awareness'),('Disaster relief'),('Child welfare');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('volunteer','organization')),
  display_name text not null check (char_length(display_name) between 1 and 100),
  district text references public.districts(name),
  town text not null default '' check (char_length(town)<=100),
  interests text not null default '' check (char_length(interests)<=500),
  skills text not null default '' check (char_length(skills)<=500),
  about text not null default '' check (char_length(about)<=1000),
  suspended boolean not null default false,
  created_at timestamptz not null default now()
);
-- Administrator rights are granted only by project owner in SQL Editor.
create table public.platform_admins (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 100),
  type text not null default 'Community group' check (char_length(type) between 1 and 100),
  district text references public.districts(name),
  town text not null default '' check (char_length(town)<=100),
  description text not null default '' check (char_length(description)<=2000),
  public_email text not null default '' check (char_length(public_email)<=254),
  public_phone text not null default '' check (char_length(public_phone)<=40),
  website text not null default '' check (char_length(website)<=500 and (website='' or website ~* '^https?://[^[:space:]]+$')),
  public_address text not null default '' check (char_length(public_address)<=200),
  latitude double precision check (latitude between 5.8 and 10),
  longitude double precision check (longitude between 79.5 and 82),
  check ((latitude is null) = (longitude is null)),
  status text not null default 'pending' check (status in ('pending','verified','rejected','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.opportunities (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  category text not null references public.categories(name),
  district text not null references public.districts(name),
  town text not null check (char_length(town) between 1 and 100),
  description text not null check (char_length(description) between 1 and 4000),
  tasks text not null check (char_length(tasks) between 1 and 2000),
  requirements text not null default '' check (char_length(requirements)<=1000),
  venue text not null check (char_length(venue) between 1 and 200),
  latitude double precision not null check (latitude between 5.8 and 10),
  longitude double precision not null check (longitude between 79.5 and 82),
  activity_date date not null,
  start_time time not null,
  end_time time,
  closing_date date check (closing_date is null or closing_date<=activity_date),
  capacity integer not null check (capacity between 1 and 1000),
  photo_path text check (char_length(photo_path)<=250),
  status text not null default 'draft' check (status in ('draft','pending','published','rejected','closed','filled','removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_time is null or end_time>start_time)
);
create index opportunities_public_idx on public.opportunities(status,activity_date,category,district);
create index opportunities_org_idx on public.opportunities(organization_id);
create table public.inquiries (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  volunteer_id uuid not null references public.profiles(id) on delete cascade,
  message text not null default '' check (char_length(message)<=500),
  status text not null default 'pending' check (status in ('pending','accepted','declined','withdrawn')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(opportunity_id,volunteer_id)
);
create index inquiries_volunteer_idx on public.inquiries(volunteer_id);
create index inquiries_opp_idx on public.inquiries(opportunity_id,status);
create table public.saved_opportunities (
  user_id uuid not null references public.profiles(id) on delete cascade,
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id,opportunity_id)
);
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  reason text not null check (reason in ('Misleading listing','Inappropriate content','Privacy or safety concern','Other concern')),
  note text not null default '' check (char_length(note)<=500),
  status text not null default 'open' check (status in ('open','resolved')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index reports_status_idx on public.reports(status);
create unique index reports_one_open_per_user_event on public.reports(reporter_id,opportunity_id) where status='open';
create table public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  target_id uuid not null,
  created_at timestamptz not null default now()
);

-- Only allow normal public roles from signup metadata. Admin cannot self-assign.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  chosen_role text;
  chosen_name text;
begin
  chosen_role := case when new.raw_user_meta_data->>'role'='organization' then 'organization' else 'volunteer' end;
  chosen_name := left(trim(coalesce(new.raw_user_meta_data->>'display_name','')),100);
  if chosen_name='' then chosen_name := 'New member'; end if;
  insert into public.profiles(id,role,display_name) values (new.id,chosen_role,chosen_name);
  if chosen_role='organization' then
    insert into public.organizations(owner_id,name) values(new.id,chosen_name);
  end if;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public,anon,authenticated;
create trigger janora_new_user after insert on auth.users for each row execute function public.handle_new_user();

-- Safe helper functions used in RLS. No role is supplied by the client.
create function public.is_admin() returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.platform_admins a join public.profiles p on p.id=a.user_id where a.user_id=auth.uid() and not p.suspended)
$$;
create function public.is_active() returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.profiles p where p.id=auth.uid() and not p.suspended)
$$;
create function public.owns_organization(p_org uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select public.is_active() and exists(select 1 from public.organizations o where o.id=p_org and o.owner_id=auth.uid())
$$;
create function public.organization_verified(p_org uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.organizations o join public.profiles p on p.id=o.owner_id where o.id=p_org and o.status='verified' and not p.suspended)
$$;
create function public.opportunity_public(p_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.opportunities o where o.id=p_id and o.status='published'
 and o.activity_date>=(now() at time zone 'Asia/Colombo')::date
 and (o.closing_date is null or o.closing_date>=(now() at time zone 'Asia/Colombo')::date)
 and public.organization_verified(o.organization_id))
$$;
create function public.owns_opportunity(p_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.opportunities o where o.id=p_id and public.owns_organization(o.organization_id))
$$;

-- Exposed tables: reads only, except via checked RPCs below.
alter table public.districts enable row level security;
alter table public.categories enable row level security;
alter table public.profiles enable row level security;
alter table public.platform_admins enable row level security;
alter table public.organizations enable row level security;
alter table public.opportunities enable row level security;
alter table public.inquiries enable row level security;
alter table public.saved_opportunities enable row level security;
alter table public.reports enable row level security;
alter table public.audit_logs enable row level security;
revoke all on table public.districts,public.categories,public.profiles,public.platform_admins,public.organizations,public.opportunities,public.inquiries,public.saved_opportunities,public.reports,public.audit_logs from anon,authenticated;
grant select on public.districts,public.categories,public.organizations,public.opportunities to anon,authenticated;
grant select on public.profiles,public.platform_admins,public.inquiries,public.saved_opportunities,public.reports,public.audit_logs to authenticated;
create policy districts_read on public.districts for select to anon,authenticated using(true);
create policy categories_read on public.categories for select to anon,authenticated using(true);
create policy profiles_read on public.profiles for select to authenticated using(id=auth.uid() or public.is_admin());
create policy admin_read on public.platform_admins for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy organization_read on public.organizations for select to anon,authenticated
using(public.organization_verified(id) or public.owns_organization(id) or public.is_admin());
create policy opportunity_read on public.opportunities for select to anon,authenticated
using(public.opportunity_public(id) or public.owns_organization(organization_id) or public.is_admin());
create policy inquiries_read on public.inquiries for select to authenticated
using((public.is_active() and (volunteer_id=auth.uid() or public.owns_opportunity(opportunity_id))) or public.is_admin());
create policy saved_read on public.saved_opportunities for select to authenticated using(user_id=auth.uid() and public.is_active());
create policy reports_read on public.reports for select to authenticated using((reporter_id=auth.uid() and public.is_active()) or public.is_admin());
create policy audit_read on public.audit_logs for select to authenticated using(public.is_admin());

-- Profile edit: role and suspension are never accepted from client.
create function public.update_profile(p_name text,p_district text,p_town text,p_interests text,p_skills text,p_about text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_active() then raise exception 'Account inactive'; end if;
 update public.profiles set display_name=trim(p_name),district=nullif(trim(p_district),''),
 town=trim(coalesce(p_town,'')),interests=trim(coalesce(p_interests,'')),
 skills=trim(coalesce(p_skills,'')),about=trim(coalesce(p_about,'')) where id=auth.uid();
end;$$;

-- A changed organization profile must be reviewed again. Public contact information
-- must belong to an organization, not an individual volunteer.
create function public.update_organization(p_name text,p_type text,p_district text,p_town text,p_description text,p_email text,p_phone text,p_website text,p_address text,p_latitude double precision,p_longitude double precision)
returns void language plpgsql security definer set search_path='' as $$
declare o public.organizations;
begin
 if not public.is_active() then raise exception 'Account inactive'; end if;
 select * into o from public.organizations where owner_id=auth.uid() for update;
 if not found or o.status='suspended' then raise exception 'Organization unavailable'; end if;
 if char_length(trim(p_name))<1 or coalesce(p_district,'')='' or char_length(trim(p_town))<1 or char_length(trim(p_description))<1 then raise exception 'Complete the required organization fields'; end if;
 if coalesce(trim(p_email),'')='' and coalesce(trim(p_phone),'')='' then raise exception 'Provide an official organization contact'; end if;
 if coalesce(trim(p_address),'')='' or p_latitude is null or p_longitude is null then raise exception 'Provide an approved public location'; end if;
 if (o.name,o.type,o.district,o.town,o.description,o.public_email,o.public_phone,o.website,o.public_address,o.latitude,o.longitude) is distinct from
 (trim(p_name),trim(p_type),p_district,trim(p_town),trim(p_description),trim(coalesce(p_email,'')),trim(coalesce(p_phone,'')),trim(coalesce(p_website,'')),trim(p_address),p_latitude,p_longitude) then
 update public.organizations set name=trim(p_name),type=trim(p_type),district=p_district,town=trim(p_town),
 description=trim(p_description),public_email=trim(coalesce(p_email,'')),public_phone=trim(coalesce(p_phone,'')),
 website=trim(coalesce(p_website,'')),public_address=trim(p_address),latitude=p_latitude,longitude=p_longitude,status='pending',updated_at=now() where id=o.id;
 end if;
end;$$;

create function public.review_organization(p_id uuid,p_status text)
returns void language plpgsql security definer set search_path='' as $$
declare o public.organizations;
begin
 if not public.is_admin() then raise exception 'Administrator required'; end if;
 if p_status not in ('verified','rejected','suspended','pending') then raise exception 'Invalid decision'; end if;
 select * into o from public.organizations where id=p_id for update;
 if not found then raise exception 'Organization not found'; end if;
 if p_status='verified' and exists(select 1 from public.profiles p where p.id=o.owner_id and p.suspended) then raise exception 'Restore the owner account first'; end if;
 if p_status='verified' and (o.district is null or o.town='' or o.description='' or o.public_address='' or o.latitude is null or o.longitude is null or (o.public_email='' and o.public_phone='')) then raise exception 'Organization profile incomplete'; end if;
 update public.organizations set status=p_status,updated_at=now() where id=p_id;
 insert into public.audit_logs(actor_id,action,target_id) values(auth.uid(),'organization_'||p_status,p_id);
end;$$;

-- Save a draft or submit for review. No caller can choose published or verified.
create function public.save_opportunity(p_id uuid,p_data jsonb,p_status text)
returns uuid language plpgsql security definer set search_path='' as $$
declare oid uuid; result_id uuid; old_status text; photo text; today date := (now() at time zone 'Asia/Colombo')::date;
begin
 if not public.is_active() then raise exception 'Account inactive'; end if;
 select id into oid from public.organizations where owner_id=auth.uid() and status<>'suspended' for update;
 if oid is null then raise exception 'Organization account required'; end if;
 if p_status not in ('draft','pending') then raise exception 'Invalid listing status'; end if;
 if p_status='pending' and not public.organization_verified(oid) then raise exception 'Organization must be verified first'; end if;
 if (p_data->>'activity_date')::date<today or (nullif(p_data->>'closing_date',''))::date<today then raise exception 'Choose current or future dates'; end if;
 photo:=nullif(p_data->>'photo_path','');
 if photo is not null and split_part(photo,'/',1)<>auth.uid()::text then raise exception 'Invalid photo path'; end if;
 if p_id is null then
 insert into public.opportunities(organization_id,title,category,district,town,description,tasks,requirements,venue,latitude,longitude,activity_date,start_time,end_time,closing_date,capacity,photo_path,status)
 values(oid,trim(p_data->>'title'),p_data->>'category',p_data->>'district',trim(p_data->>'town'),trim(p_data->>'description'),trim(p_data->>'tasks'),trim(coalesce(p_data->>'requirements','')),trim(p_data->>'venue'),(p_data->>'latitude')::double precision,(p_data->>'longitude')::double precision,(p_data->>'activity_date')::date,(p_data->>'start_time')::time,nullif(p_data->>'end_time','')::time,nullif(p_data->>'closing_date','')::date,(p_data->>'capacity')::integer,photo,p_status) returning id into result_id;
 else
 select status into old_status from public.opportunities where id=p_id and organization_id=oid for update;
 if not found or old_status in ('removed','closed','filled') then raise exception 'Listing cannot be edited'; end if;
 if (p_data->>'capacity')::integer < (select count(*) from public.inquiries i where i.opportunity_id=p_id and i.status='accepted') then raise exception 'Capacity cannot be below the number of accepted inquiries'; end if;
 update public.opportunities set title=trim(p_data->>'title'),category=p_data->>'category',district=p_data->>'district',town=trim(p_data->>'town'),
 description=trim(p_data->>'description'),tasks=trim(p_data->>'tasks'),requirements=trim(coalesce(p_data->>'requirements','')),
 venue=trim(p_data->>'venue'),latitude=(p_data->>'latitude')::double precision,longitude=(p_data->>'longitude')::double precision,
 activity_date=(p_data->>'activity_date')::date,start_time=(p_data->>'start_time')::time,end_time=nullif(p_data->>'end_time','')::time,
 closing_date=nullif(p_data->>'closing_date','')::date,capacity=(p_data->>'capacity')::integer,photo_path=photo,status=p_status,updated_at=now() where id=p_id;
 result_id:=p_id;
 end if;
 return result_id;
end;$$;

create function public.close_opportunity(p_id uuid,p_status text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.owns_opportunity(p_id) or p_status not in ('closed','filled') then raise exception 'Not authorized'; end if;
 update public.opportunities set status=p_status,updated_at=now() where id=p_id and status='published';
 if not found then raise exception 'Only published listings can be closed'; end if;
end;$$;

create function public.review_opportunity(p_id uuid,p_status text)
returns void language plpgsql security definer set search_path='' as $$
declare e public.opportunities;
begin
 if not public.is_admin() then raise exception 'Administrator required'; end if;
 select * into e from public.opportunities where id=p_id for update;
 if not found then raise exception 'Listing not found'; end if;
 if p_status='published' then
   if e.status<>'pending' or not public.organization_verified(e.organization_id) or e.activity_date<(now() at time zone 'Asia/Colombo')::date or (e.closing_date is not null and e.closing_date<(now() at time zone 'Asia/Colombo')::date) then raise exception 'Listing is not eligible for approval'; end if;
 elsif p_status='rejected' then
   if e.status<>'pending' then raise exception 'Only pending listings can be rejected'; end if;
 elsif p_status='removed' then
   if e.status='draft' then raise exception 'Draft listings are not public'; end if;
 else raise exception 'Invalid review decision'; end if;
 update public.opportunities set status=p_status,updated_at=now() where id=p_id;
 insert into public.audit_logs(actor_id,action,target_id) values(auth.uid(),'opportunity_'||p_status,p_id);
end;$$;

create function public.toggle_saved(p_id uuid)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if not public.is_active() or not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='volunteer') then raise exception 'Volunteer account required'; end if;
 delete from public.saved_opportunities where user_id=auth.uid() and opportunity_id=p_id;
 if found then return false; end if;
 if not public.opportunity_public(p_id) then raise exception 'Listing unavailable'; end if;
 insert into public.saved_opportunities(user_id,opportunity_id) values(auth.uid(),p_id) on conflict do nothing;
 return true;
end;$$;

create function public.create_inquiry(p_id uuid,p_message text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_active() or not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='volunteer') then raise exception 'Volunteer account required'; end if;
 if not public.opportunity_public(p_id) then raise exception 'Opportunity unavailable'; end if;
 insert into public.inquiries(opportunity_id,volunteer_id,message)
 values(p_id,auth.uid(),trim(coalesce(p_message,'')))
 on conflict(opportunity_id,volunteer_id) do update set message=excluded.message,status='pending',updated_at=now()
 where public.inquiries.status='withdrawn';
 if not found then raise exception 'Interest already recorded'; end if;
end;$$;

-- Only expose a volunteer's chosen display name to the responsible organization.
-- Never expose the auth email, private profile fields or exact volunteer location.
create function public.my_inquiries()
returns table(id uuid,opportunity_id uuid,title text,volunteer_name text,message text,status text,created_at timestamptz)
language sql stable security definer set search_path='' as $$
 select i.id,i.opportunity_id,e.title,p.display_name,i.message,i.status,i.created_at
 from public.inquiries i join public.opportunities e on e.id=i.opportunity_id join public.profiles p on p.id=i.volunteer_id
 where public.is_active() and (i.volunteer_id=auth.uid() or public.owns_opportunity(i.opportunity_id))
 order by i.created_at desc
$$;

create function public.decide_inquiry(p_id uuid,p_status text)
returns void language plpgsql security definer set search_path='' as $$
declare i public.inquiries; e public.opportunities; accepted_count integer;
begin
 if not public.is_active() then raise exception 'Account inactive'; end if;
 select * into i from public.inquiries where id=p_id for update;
 if not found then raise exception 'Inquiry not found'; end if;
 if p_status='withdrawn' then
   if i.volunteer_id<>auth.uid() or i.status not in ('pending','accepted') then raise exception 'Not authorized'; end if;
 elsif p_status in ('accepted','declined') then
   if not public.owns_opportunity(i.opportunity_id) or i.status<>'pending' then raise exception 'Not authorized'; end if;
   if p_status='accepted' then
     select * into e from public.opportunities where id=i.opportunity_id for update;
     if not public.opportunity_public(e.id) then raise exception 'Opportunity is unavailable'; end if;
     select count(*) into accepted_count from public.inquiries x where x.opportunity_id=e.id and x.status='accepted';
     if accepted_count>=e.capacity then raise exception 'Volunteer capacity reached'; end if;
   end if;
 else raise exception 'Invalid decision'; end if;
 update public.inquiries set status=p_status,updated_at=now() where id=p_id;
end;$$;

create function public.create_report(p_id uuid,p_reason text,p_note text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_active() or not public.opportunity_public(p_id) then raise exception 'Listing unavailable or account inactive'; end if;
 if exists(select 1 from public.reports where reporter_id=auth.uid() and opportunity_id=p_id and status='open') then raise exception 'You already have an open report'; end if;
 insert into public.reports(reporter_id,opportunity_id,reason,note) values(auth.uid(),p_id,p_reason,trim(coalesce(p_note,'')));
end;$$;
create function public.resolve_report(p_id uuid)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Administrator required'; end if;
 update public.reports set status='resolved',resolved_at=now() where id=p_id and status='open';
 if not found then raise exception 'Report not found'; end if;
 insert into public.audit_logs(actor_id,action,target_id) values(auth.uid(),'report_resolved',p_id);
end;$$;

create function public.set_account_suspended(p_user uuid,p_suspended boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() or p_user=auth.uid() or exists(select 1 from public.platform_admins where user_id=p_user) then raise exception 'Not authorized'; end if;
 update public.profiles set suspended=p_suspended where id=p_user;
 if not found then raise exception 'Account not found'; end if;
 if p_suspended then update public.organizations set status='suspended',updated_at=now() where owner_id=p_user; end if;
 insert into public.audit_logs(actor_id,action,target_id) values(auth.uid(),case when p_suspended then 'account_suspended' else 'account_restored' end,p_user);
end;$$;

-- Explicit function execution grants. Do not allow anonymous mutations.
revoke execute on function public.is_admin(),public.is_active(),public.owns_organization(uuid),public.organization_verified(uuid),public.opportunity_public(uuid),public.owns_opportunity(uuid) from public,anon,authenticated;
grant execute on function public.is_admin(),public.is_active(),public.owns_organization(uuid),public.organization_verified(uuid),public.opportunity_public(uuid),public.owns_opportunity(uuid) to anon,authenticated;
revoke execute on function public.update_profile(text,text,text,text,text,text),public.update_organization(text,text,text,text,text,text,text,text,text,double precision,double precision),public.review_organization(uuid,text),public.save_opportunity(uuid,jsonb,text),public.close_opportunity(uuid,text),public.review_opportunity(uuid,text),public.toggle_saved(uuid),public.create_inquiry(uuid,text),public.my_inquiries(),public.decide_inquiry(uuid,text),public.create_report(uuid,text,text),public.resolve_report(uuid),public.set_account_suspended(uuid,boolean) from public,anon,authenticated;
grant execute on function public.update_profile(text,text,text,text,text,text),public.update_organization(text,text,text,text,text,text,text,text,text,double precision,double precision),public.review_organization(uuid,text),public.save_opportunity(uuid,jsonb,text),public.close_opportunity(uuid,text),public.review_opportunity(uuid,text),public.toggle_saved(uuid),public.create_inquiry(uuid,text),public.my_inquiries(),public.decide_inquiry(uuid,text),public.create_report(uuid,text,text),public.resolve_report(uuid),public.set_account_suspended(uuid,boolean) to authenticated;

-- Private bucket: read only owned or approved listing photos; no public bucket.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 values('opportunity-photos','opportunity-photos',false,5242880,array['image/jpeg','image/png','image/webp'])
 on conflict(id) do nothing;
create policy janora_photo_insert on storage.objects for insert to authenticated
with check(bucket_id='opportunity-photos' and public.is_active() and (storage.foldername(name))[1]=auth.uid()::text
 and exists(select 1 from public.organizations o where o.owner_id=auth.uid() and o.status<>'suspended'));
create policy janora_photo_read on storage.objects for select to anon,authenticated
using(bucket_id='opportunity-photos' and ((public.is_active() and (storage.foldername(name))[1]=auth.uid()::text) or public.is_admin()
 or exists(select 1 from public.opportunities e where e.photo_path=name and public.opportunity_public(e.id))));
create policy janora_photo_delete on storage.objects for delete to authenticated
using(bucket_id='opportunity-photos' and public.is_active() and (storage.foldername(name))[1]=auth.uid()::text
 and not exists(select 1 from public.opportunities e where e.photo_path=name));
commit;
