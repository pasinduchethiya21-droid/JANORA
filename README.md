# IMPORTANT — V3 Sri Lanka local upgrade

Read [UPGRADE-V3.md](UPGRADE-V3.md) first. For V2 installations run only 004. The older V2 API instructions below are historical and no longer activate global feeds. For a fresh setup apply 001, 003 and 004, then 002 after registration.

# JANORA — Connecting Hearts. Creating Opportunities.

Sri Lanka-focused volunteer discovery and management application. This is the real application source for an empty, new JANORA installation. The application contains **no demo accounts, mock listings or simulated authentication**. Actual users, organizations and activities are stored in Supabase once it has been configured.

## Technology

- Frontend: Vite + JavaScript (ES modules), HTML and responsive CSS.
- Backend: Supabase Auth, PostgreSQL, Row Level Security (RLS), protected database RPCs and private Storage.
- Maps: OpenStreetMap embedded location view and Google Maps direction links. No location permission is required.
- Hosting: static output suitable for Cloudflare Pages, with Supabase providing the backend.
- Automation: Node tests and in-memory PostgreSQL integration tests (PGlite). Test records are isolated inside the tests; they are never inserted into your live database.

The frontend retains the custom JANORA design from the earlier prototype, but its mock data and local role-switching have been removed. React and Tailwind were recommendations in the study; Vite with modular JavaScript was selected to preserve the existing design and simplify setup.

## Implement the project step by step

### 1. Open and install

Install a supported Node.js LTS release (Node 22.12+ recommended; modern Node 24 LTS is suitable), then extract this ZIP. Open the JANORA folder in VS Code and run in its terminal:

```bash
npm.cmd ci
npm.cmd run dev
```

Open the local URL printed by Vite (usually http://127.0.0.1:5173). Until Supabase is configured, the website shows an explicit setup notice and empty public lists. It does not pretend to have a live backend.

### 2. Create the Supabase project

Use a new project you are authorized to manage. In the dashboard, create a project, then open **SQL Editor**. Open the supplied file `supabase/001_schema.sql` and run the entire script from start to finish once in the new project. It creates the database tables, district/category lookup values, security policies, Auth signup trigger, RPC functions and the private opportunity-photo bucket. It does not seed people or opportunities.

Do not run it repeatedly on an existing database. If a migration fails, inspect the error before retrying; the migration is wrapped in a transaction. The included integration tests use a local PostgreSQL-compatible environment that mocks Supabase's auth and storage schemas.

### 3. Connect the frontend

In your Supabase dashboard, locate the project URL and **publishable** API key (the Connect panel or Settings > API Keys). Create a copy of `.env.example` named `.env.local` in JANORA's root using VS Code. Replace the placeholders with your own public values:

```dotenv
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
VITE_SUPPORT_EMAIL=
```

The key must be a publishable key (or legacy anon key). Never use a secret, service_role key, database password or private access token in Vite or share it in chat. Set VITE_SUPPORT_EMAIL to the platform's official public support address before launching. Restart the Vite server after changing environment values.

### 4. Configure Auth

In Supabase Authentication settings, enable email/password login and email confirmation. Set the Site URL to the development address while testing, and add the exact local callback URL to the allowed redirect list. Later update the Site URL and allowed redirects to your real deployment address.

Register a real volunteer or organization account. Confirm its email, then log in. The Auth trigger creates the profile and, for an organization account, its pending organization record. Password reset uses the emailed recovery link; use the same browser that initiated the request so PKCE can complete. Configure reliable production email delivery (custom SMTP or a supported equivalent) and review its quotas; development email limits differ from production needs.

### 5. Grant the administrator role securely

Register a separate real account and confirm its email. Open `supabase/002_admin_SETUP.sql`, replace its placeholder with the verified administrator email, and run that file in your Supabase SQL Editor as the project owner. Confirm the query returns the intended account.

No user can choose "administrator" during sign-up. The app determines administrator access from the protected `platform_admins` table. Log out and sign in again after granting access.

### 6. Verify the end-to-end workflow

1. Create and verify an organization profile with an official contact and approved public location.
2. Sign in as the administrator and independently review the organization's information before granting verification.
3. Sign in as the organization, create a listing, save a draft or submit it for review.
4. Approve the listing as administrator. It now appears in public discovery.
5. Sign in as a volunteer, save the listing and send an expression of interest.
6. Sign in as the organization, accept or decline the inquiry. The volunteer can see the updated status.
7. Submit a report, then review it as administrator and resolve or remove the listing as appropriate.

See `docs/ACCEPTANCE_CHECKLIST.md` for additional cross-account and safety tests.

### 7. Build and deploy when ready

```bash
npm run check
npm test
npm run build
npm run preview
```

The build output is `dist/`. Push the source files (not .env.local, node_modules or dist) to a repository you manage. For Cloudflare Pages, use the Vite build command `npm run build`, output directory `dist`, and configure the public VITE_ environment variables in the build settings. Add the deployed site's exact URL to Supabase Authentication Site URL / allowed redirects. Update the public support email and authentication email delivery settings. The supplied `public/_headers` adds basic security headers on Cloudflare Pages; if using a custom Supabase domain, adjust the Content Security Policy accordingly.

Free-tier hosting may be enough for early testing; confirm current limits, pricing, email delivery, backup, storage and map usage policies before public use. A public subdomain is possible without buying a custom domain.

## Project structure

```text
JANORA/
  index.html
  package.json
  package-lock.json
  .env.example
  .gitignore
  public/              hero image, hosting headers and redirects
  src/
    app.js             pages, dashboards, forms and events
    api.js             Supabase client, reads, Auth, RPCs and uploads
    utils.js           validation, maps, search and formatting
    style.css          responsive JANORA design
  supabase/
    001_schema.sql     full schema, RLS and server-side operations
    002_admin_SETUP.sql
  tests/
    database.test.js  isolated PostgreSQL security / workflow tests
    utils.test.js
  docs/
    ACCEPTANCE_CHECKLIST.md
    ARCHITECTURE.md
```

## Scope and launch status

The MVP implements real accounts, profile editing, organization verification, public listing search/pagination and maps, publishing approval, photos, bookmarks, inquiries, reports, admin account restrictions and audit records. Admin verification is a manual process; a badge does not guarantee an organization's safety.

**Before public deployment:** a Supabase project must be connected, the migration must be applied, a verified admin account must be assigned, and the connected workflow must be tested on the actual project. Review security, privacy, safeguarding and legal obligations with the project owner. Only approved public meeting locations should be published. Do not publish private volunteer contact details, unapproved child imagery or sensitive institution locations. For under-18 participation, require guardian approval and appropriate supervision. Do not collect real identity documents through the app; verify organizations through a separate approved process.

Not included in this MVP: real-time chat, automatic verification, attendance/hour certificates, bulk email notifications, multilingual translation, paid services, and a dedicated Google Maps JavaScript API integration. Map display uses OpenStreetMap with Google Maps directions to minimize initial complexity and costs, subject to project owner approval. No live backend was provisioned because credentials and project access have not been supplied.

## Official references

- Supabase API keys: https://supabase.com/docs/guides/getting-started/api-keys
- Supabase RLS: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase Auth: https://supabase.com/docs/guides/auth
- Cloudflare Pages: https://developers.cloudflare.com/pages/
- Vite: https://vite.dev/guide/

## Version 2 — API imports, language and appearance

**Existing v1 database:** run only `supabase/003_external_feeds.sql` once; keep your current data.
**New database:** run 001 then 003 (run 002 after administrator registration, as described above).
The frontend now expects the 003 schema. No live external service or Supabase project is preconfigured.

### Configure the real feed backend

1. Install the official Supabase CLI using its documented method: https://supabase.com/docs/guides/local-development/cli/getting-started .
2. In the extracted JANORA directory, link the project you own: `supabase login` then `supabase link --project-ref YOUR_PROJECT_REF`.
3. Set the allowed frontend origins (comma-separated, no trailing slash):
   `supabase secrets set JANORA_ALLOWED_ORIGINS=http://127.0.0.1:5173,http://localhost:5173`
   Add your actual public HTTPS origin when deploying.
4. Deploy: `supabase functions deploy sync-feeds --no-verify-jwt`. The function itself verifies the supplied session with Supabase Auth and calls the database admin check before processing any feed. Service credentials stay on the server. Do not put secrets into Vite.
5. In the administrator dashboard select **External feeds → Sync feeds**. Review import history. Every new/changed record is private until an administrator approves it.
6. Open **Community needs** to see approved records categorized by their actual source type. No reports or map places are misrepresented as volunteer jobs.

### Source configuration

| Source | API configuration | Data |
|---|---|---|
| HDX | CKAN dataset search; enabled by default | Dataset metadata, not active help requests |
| ReliefWeb | Set `RELIEFWEB_APPNAME` to your approved appname | Sri Lanka humanitarian report titles and links |
| OpenStreetMap | Set `JANORA_ENABLE_OSM=true` | Community centre/library directory, not requests; attribution © OpenStreetMap contributors |
| Sri Lanka government open data | Set `JANORA_GOV_DATA_URL` to the authorized HTTPS CKAN package_search endpoint | Dataset metadata |
| Idealist | Authorized partner URL and optional token: `JANORA_IDEALIST_URL`, `JANORA_IDEALIST_TOKEN` | Volunteer listings |
| ManKiwwa | Authorized partner URL and optional token: `JANORA_MANKIWWA_URL`, `JANORA_MANKIWWA_TOKEN` | Civic issues |
| City Voice | Authorized partner URL and optional token: `JANORA_CITYVOICE_URL`, `JANORA_CITYVOICE_TOKEN` | Civic issues |

There is no verified public API endpoint for the last three providers in this project. The partner adapters require the provider to authorize access and supply an endpoint or an authorized server-side adapter that returns:
```json
{"items":[{"id":"provider-record-id","title":"Public title","summary":"Public summary","url":"https://provider.example/item","language":"en","district":"Colombo","published_at":"2026-01-01T00:00:00Z","expires_at":null,"closed":false}]}
```
Use only public, non-sensitive, reuse-authorized records. Never pass personal complaint text, names, contact details, home addresses, precise civic issue locations or identifiable child information. Civic issue summary and district are discarded by the adapter, but administrators MUST verify titles and links too. Do not encourage members to repair infrastructure or respond to unsafe incidents. Use the appropriate authority.

References: https://apidoc.reliefweb.int/ ; https://data.humdata.org/ ; https://wiki.openstreetmap.org/wiki/Overpass_API ; https://www.openstreetmap.org/copyright ; https://data.gov.lk/ ; https://www.idealist.org/ . Availability, terms and provider limits must be checked before production use. No live provider or production project has been tested with credentials. Sync is manual by an authenticated administrator, not a scheduled background task; use it sparingly.

### Security and language

- Supabase Auth handles passwords using server-side password hashing; passwords are never stored in application tables. Email verification and reset flows are included. Enable strong password requirements, rate limits, CAPTCHA if appropriate (additional client integration required), and production SMTP in your Supabase project. Supabase publishes security configuration guidance at https://supabase.com/docs/guides/auth .
- RLS and protected RPCs restrict writes, prevent privilege escalation and limit private data. The new import RPC is service-role-only and publication is administrator-only.
- The hamburger menu gives access to English, Sinhala and Tamil, light/dark/ocean/high-contrast themes, and browser fullscreen. Language/theme preferences are local to the browser. The translation dictionary covers core navigation, forms, dashboard labels and feed pages; some existing long messages, browser-native validation, backend errors, and dynamic content can remain in English. Review Sinhala/Tamil wording with fluent reviewers before launch.
- External titles/summaries and organization listing content can be translated manually in the review/listing forms, with original content as fallback. No automatic translation API or machine translation service is configured. Organizations and names are not automatically translated.
- API results, supply of actual opportunities and full browser testing require a real configured project. The included tests use isolated synthetic records only.
