# Architecture and authorization

```
Browser (Vite + JS)
  ├── Supabase Auth (email/password, verified email, recovery)
  ├── Supabase Data API (public and account-scoped reads)
  ├── PostgreSQL RPCs (checked writes and admin decisions)
  └── Private Storage (permission-checked signed photo URLs)
```

## Data relationships

- auth.users 1:1 profiles. Registration reads only a whitelisted account type from user metadata.
- profiles 1:0..1 organizations for the owner.
- Organizations 1:N opportunities.
- Opportunities and volunteers N:M through inquiries (unique pair).
- Volunteer profiles and opportunities N:M through saved_opportunities.
- Reports point to a reporter and opportunity.
- platform_admins is an owner-managed authorization table; users cannot insert or modify it.
- Audit logs store administrator action, actor, target, and timestamp.
- District and category lookups are controlled by database foreign keys.

## Authorization

Direct write rights to application tables are revoked from public API roles. Checked security-definer functions perform mutations; each fixes search_path, uses auth.uid(), and enforces the proper ownership, role, state and eligibility. All exposed application tables have RLS enabled.

Public queries are limited to verified organizations and published, non-expired listings. Drafts, pending, rejected, removed and suspended organization listings are invisible to visitors. A changed organization profile returns to verification. An edited listing must be reviewed again before publication.

Private profiles are readable by their account and authorized administrators. An organization receives only the display name and message for inquiries to its own opportunities. The app never reads auth user emails of other accounts. Administrators are bootstrapped using the project owner's SQL Editor.

Signed image URLs are valid for 15 minutes. The private Storage policies only allow upload in the authenticated organization owner's folder, and permit reading a photo if its listing is public or the requester owns the file or is an administrator. Do not publish sensitive photos: a valid signed URL may remain usable until expiry even after moderation. The application removes an unreferenced prior photo on a successful replacement when allowed.

## Deployment architecture

Cloudflare Pages serves static built files. Supabase hosts the live backend. No elevated key belongs in browser code. The included VITE_ variables are public configuration values, not private credentials. The static client never trusts a local UI role as authorization.

This MVP fetches up to 10,000 authorized rows per entity in batches and paginates the discovery view. Move to database-side search and cursor pagination for larger usage. Real email, monitoring, rate limits, backups, retention policies and abuse moderation must be configured operationally before public use.
