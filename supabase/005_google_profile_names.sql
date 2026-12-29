-- JANORA V3: Google display name fix. Run once after 001–004.
-- Transactional, safe to rerun, retains roles, permissions and edited names.
begin;

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  chosen_role text;
  chosen_name text;
  is_google boolean := coalesce(new.raw_app_meta_data->>'provider' = 'google', false);
begin
  chosen_role := case
    when not is_google and new.raw_user_meta_data->>'role' = 'organization' then 'organization'
    else 'volunteer'
  end;
  chosen_name := left(coalesce(
    nullif(btrim(new.raw_user_meta_data->>'display_name'), ''),
    case when is_google then nullif(btrim(new.raw_user_meta_data->>'full_name'), '') end,
    case when is_google then nullif(btrim(new.raw_user_meta_data->>'name'), '') end,
    'New member'
  ), 100);
  insert into public.profiles(id, role, display_name)
    values (new.id, chosen_role, chosen_name);
  if chosen_role = 'organization' then
    insert into public.organizations(owner_id, name) values (new.id, chosen_name);
  end if;
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- Repair previously created Google volunteer profiles still using the default.
-- Do not change edited names, organizations, suspended accounts or roles.
with google_names as (
  select u.id, left(coalesce(
    nullif(nullif(btrim(u.raw_user_meta_data->>'display_name'), ''), 'New member'),
    nullif(btrim(u.raw_user_meta_data->>'full_name'), ''),
    nullif(btrim(u.raw_user_meta_data->>'name'), '')
  ), 100) as display_name
  from auth.users u
  where u.raw_app_meta_data->>'provider' = 'google'
)
update public.profiles p
set display_name = g.display_name
from google_names g
where p.id = g.id
  and p.role = 'volunteer'
  and not p.suspended
  and p.display_name = 'New member'
  and g.display_name is not null
  and btrim(g.display_name) <> ''
  and g.display_name <> 'New member';

commit;
