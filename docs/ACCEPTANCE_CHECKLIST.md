# JANORA acceptance checklist

Run against a controlled Supabase project with authorized test accounts and no sensitive information. The included automated tests use an isolated, in-memory PostgreSQL-compatible database, not the hosted service.

## Local checks
- [ ] npm ci succeeds
- [ ] npm run check succeeds
- [ ] npm test succeeds
- [ ] npm run build succeeds
- [ ] With no environment config, no fictitious users or listings appear
- [ ] Mobile/desktop layout is readable and forms can be used by keyboard

## Live authentication
- [ ] Sign up separately as a volunteer and organization
- [ ] Email confirmation arrives, sign-in works, sign-out clears account views
- [ ] Password reset completes via configured link
- [ ] Administrator role is assigned only through owner SQL Editor
- [ ] A normal user cannot grant themselves administrator access
- [ ] Profile edits cannot change role or suspension state

## Organization, listings and discovery
- [ ] Pending organization is not publicly visible
- [ ] Admin can review official contact, approved public meeting location and description
- [ ] Verified organization can create, edit, submit listings, and close or mark them filled
- [ ] Admin can approve, reject or remove a listing
- [ ] Drafts and pending/unverified listings are not public
- [ ] Published listings appear with correct category, location, schedule, photos and directions
- [ ] Keyword, district, category, date, organization type and sort filters work
- [ ] A listing becomes hidden after closing date or event date
- [ ] Bookmarks persist on another signed-in device
- [ ] Images are readable only by permitted users before review
- [ ] Verify public image display and image replacement after approval

## Inquiry and admin privacy
- [ ] Volunteer can send interest; duplicate active inquiry is refused
- [ ] Volunteer sees their own inquiry and can withdraw
- [ ] Organization sees only inquiries for its own opportunities; it cannot read private volunteer profile data
- [ ] Organization can accept/decline pending inquiry, with capacity limit enforced
- [ ] Unrelated account cannot view or mutate another user's private records
- [ ] Admin can review reports, resolve them, remove listings and restrict accounts
- [ ] Admin actions appear in audit log
- [ ] Suspended organization listings disappear from public results

## Public launch
- [ ] Email confirmation, password recovery, email deliverability and rate limits verified
- [ ] RLS negative tests run with actual Supabase accounts
- [ ] Production HTTPS URL and auth redirect allowlist set
- [ ] Approved organization verification and volunteer safeguarding policies agreed
- [ ] Official support contact configured and moderation staffing arranged
- [ ] Privacy policy, data retention/deletion procedure and consent process established
- [ ] Hosting quotas, backups, image moderation, map usage rules and operating costs checked
- [ ] No test or unverified content visible publicly
