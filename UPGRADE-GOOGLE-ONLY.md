# JANORA — Google-only authentication update

This incremental update is based on JANORA Maps + community review approval fix.
It preserves the existing Supabase project, data and administrator permissions.
No SMTP, new OAuth client, new account database, domain or Vercel environment changes are needed for Google-only sign-in.

## 1. Check account access BEFORE switching
- Back up your current project files and database. Keep the existing version available for rollback.
- In the existing JANORA website, sign out and use Continue with Google with your existing administrator's verified Google account. Confirm the Administrator dashboard appears. Repeat for existing organizations and other accounts that must retain access.
- Supabase may automatically link verified accounts with matching emails. Do not assume an account has linked; check the original user ID and account role in Authentication > Users. Do not delete or recreate users to migrate them.
- In the Supabase SQL Editor, use the following read-only query to count profiles that have not linked a Google identity:

```sql
select p.role,
       count(*) filter (where not exists (
         select 1 from auth.identities i where i.user_id=p.id and i.provider='google'
       )) as without_google,
       count(*) as total
from public.profiles p
group by p.role;

select count(*) as administrators_without_google
from public.platform_admins a
where not exists (
  select 1 from auth.identities i where i.user_id=a.user_id and i.provider='google'
);
```

If an administrator or other necessary existing account has not linked Google, stop and resolve that account's access first. Existing users without a Google identity may find themselves locked out if you disable the email provider. Do not grant administrator privileges to a different user just to work around this issue.

## 2. Apply the SQL migration
Open your existing Supabase project → SQL Editor → New query.
Open `supabase/006_google_organization.sql` in this ZIP, copy the entire text, and Run.
Do NOT rerun 001–005 or delete tables. Migration 006 adds only the registration RPC, grants and an audit entry when an organization is registered. It does not change existing account roles.
The RPC requires a confirmed Google identity, explicit authorization confirmation, active non-admin profile, and no saved opportunities or volunteer inquiries. A successful registration creates a pending organization linked to the same authenticated profile. Only administrators can verify organizations.

## 3. Copy the files
Extract the archive. Inside your existing JANORA folder, replace only the supplied files with the same relative paths. Keep .env.local, package files, images, CSS, all other source files and migration history.
- src/app.js
- src/api.js
- src/i18n.js
- public/privacy.html
- supabase/006_google_organization.sql
- tests/form-submit.test.js
- tests/google-organization.test.js
- UPGRADE-GOOGLE-ONLY.md

## 4. Test locally
In a terminal at the existing project root:
```powershell
npm.cmd run dev
```
Open http://127.0.0.1:5173/ (or the port printed by Vite).

- Log in: only Continue with Google, with safeguarding consent.
- Join JANORA: choose Volunteer or Organization, accept guidelines, then Continue with Google.
- Organization: sign in, confirm authorization, enter organization name. The organization profile opens and is pending review. Complete profile using official public organization details. An administrator must verify before publishing.
- Existing Google volunteers without volunteer activity can also open Register an organization from their dashboard or Post an opportunity. An existing volunteer with bookmarks/inquiries must use a separate authorized organization account; no activity is deleted.
- Test admin Google login again, community request approval, and existing map links.

```powershell
npm.cmd test
npm.cmd run build
```

## 5. Deploy
Stage only the update files (do not stage .env.local, secrets or saved dashboard HTML):
```powershell
git add src/app.js src/api.js src/i18n.js public/privacy.html supabase/006_google_organization.sql tests/form-submit.test.js tests/google-organization.test.js UPGRADE-GOOGLE-ONLY.md
git commit -m "Use Google-only authentication and organization onboarding"
git push origin main
```
Wait for Vercel deployment. Open https://janora-sigma.vercel.app/ in a new private browser window and repeat the Google login tests.

## 6. Disable the ordinary Email provider in Supabase (only after successful tests)
In your existing project, open Authentication → Sign In / Providers.
Keep Google enabled and disable Email (and any other unused authentication providers).
Keep Allow new users to sign up enabled so new Google users can join. Do NOT turn off Confirm Email as a substitute for disabling the Email provider.
Save. Verify that Google login and registration still work and that a fresh ordinary email/password sign-in for a test account is rejected. Also note that already-issued sessions may remain valid until signed out or expired. If an existing necessary account cannot sign in, restore the provider setting immediately and investigate the identity link before trying again.
This setting is not changed by uploading the ZIP, and the ZIP alone does not disable the hosted Auth API's password methods.

## 7. Rollback
If needed, re-enable Email in Supabase and restore the previous source version. Do not drop existing organizations or user profiles. Migration 006 is additive.

## Verification
Local production build and 23 automated tests passed, including the existing map/community approval regressions and new organization security checks using a local PostgreSQL-compatible PGlite fixture. Real hosted OAuth, Supabase provider settings and Vercel deployment still need your verification. Google OAuth avoids JANORA email confirmation and password-reset emails; it does not provide unlimited email delivery or remove service quotas.

Official documentation:
- https://supabase.com/docs/guides/auth/general-configuration
- https://supabase.com/docs/guides/auth/identities
- https://supabase.com/docs/guides/security/production-checklist
