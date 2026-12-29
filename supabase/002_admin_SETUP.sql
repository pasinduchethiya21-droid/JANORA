-- DO NOT run this file until an actual admin account has registered and confirmed email.
-- Replace the email below with the project owner's actual administrator account email.
-- Run in SQL Editor. Never paste an admin grant into client JavaScript.
insert into public.platform_admins(user_id)
select id from auth.users where lower(email)=lower('REPLACE_WITH_ADMIN_EMAIL')
on conflict (user_id) do nothing;
-- Verify the account was found (one row should be returned).
select p.id,p.display_name,p.role from public.profiles p
join public.platform_admins a on a.user_id=p.id;
