-- JANORA: allow an authenticated Google-connected volunteer to register a
-- pending organization. Existing roles, profiles, IDs and records are retained.
begin;
create or replace function public.register_google_organization(p_name text,p_confirm boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_name text := btrim(coalesce(p_name,''));
  v_org uuid;
begin
  if v_uid is null then raise exception 'Active account required.'; end if;
  select * into v_profile from public.profiles where id=v_uid for update;
  if not found or v_profile.suspended then raise exception 'Active account required.'; end if;
  if exists(select 1 from public.platform_admins where user_id=v_uid) then
    raise exception 'Administrator accounts cannot change account type.';
  end if;
  -- Trust the Auth-owned identity table, not caller-supplied user metadata.
  if not exists(select 1 from auth.identities i join auth.users u on u.id=i.user_id
    where i.user_id=v_uid and i.provider='google' and u.email_confirmed_at is not null) then
    raise exception 'A confirmed Google account is required.';
  end if;
  if p_confirm is distinct from true then raise exception 'Organization authorization confirmation required.'; end if;
  if char_length(v_name) not between 1 and 100 then raise exception 'Enter an organization name of 1 to 100 characters.'; end if;
  if v_profile.role='organization' then
    select id into v_org from public.organizations where owner_id=v_uid;
    if found then return v_org; end if;
    raise exception 'Organization profile unavailable.';
  end if;
  if exists(select 1 from public.saved_opportunities where user_id=v_uid)
     or exists(select 1 from public.inquiries where volunteer_id=v_uid) then
    raise exception 'Use a separate Google account for your organization if you have existing volunteer activity.';
  end if;
  insert into public.organizations(owner_id,name,status) values(v_uid,v_name,'pending') returning id into v_org;
  update public.profiles set role='organization' where id=v_uid;
  insert into public.audit_logs(actor_id,action,target_id) values(v_uid,'organization_registered',v_org);
  return v_org;
end;
$$;
revoke execute on function public.register_google_organization(text,boolean) from public,anon,authenticated;
grant execute on function public.register_google_organization(text,boolean) to authenticated;
commit;
