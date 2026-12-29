# JANORA V3 — Sri Lanka local community requests

This is a source-only upgrade of V2. Existing Supabase user accounts, admin roles, organizations, opportunities, and external feed history remain intact. There are no demo records or new credentials.

## Upgrade your existing JANORA installation (Windows)

1. Stop Vite (Ctrl+C). Make a backup copy of your current project and keep your existing `.env.local` and `.git` directory. Never upload passwords, secret keys, downloaded dashboard HTML, or `.env.local` to GitHub.
2. Extract this ZIP separately. Copy only the changed files/folders into the existing JANORA repository (do NOT replace or delete .git or .env.local):
   - `src/`
   - `supabase/004_local_community.sql`
   - `supabase/functions/sync-feeds/providers.mjs` (or the entire supplied function directory)
   - `tests/`
   - `package.json`, `package-lock.json`, `README.md`, `UPGRADE-V3.md`
3. In the existing Supabase project's SQL Editor, run **004_local_community.sql once**. Do NOT run 001, 002 or 003 again. No new project is needed. If 004 errors, stop and inspect the error; it is transactional.
4. In VS Code, from your existing JANORA folder, run:
   ```powershell
   npm.cmd ci
   npm.cmd run dev
   ```
5. In a separate terminal, use your already-authorized Supabase CLI to deploy the updated importer. If the CLI was removed by npm ci, use npx.cmd supabase (which can prompt to install), or reinstall it as a dev dependency as before:
   ```powershell
   npx.cmd supabase link --project-ref YOUR_EXISTING_PROJECT_REF
   npx.cmd supabase functions deploy sync-feeds --use-api
   ```
   Existing allowed origins and keys remain unchanged. No need to re-run the previous HDX/OpenStreetMap/ReliefWeb setup. Those providers are not called by V3.
6. Test using a real account: community needs > submit a request > select a Sri Lankan district, category and type, title and description, check the confirmation > submit. Admin dashboard > Community review > review details > verify safety/privacy/relevance, then approve. Public Community needs should show the approved request. Test withdrawal from My requests. The administrator can resolve or reject it.
7. On External feeds, no local feeds is a normal status until an authorized partner supplies a valid API or an authorized feed adapter. See below.

## Local partners (authorized access only)

The local API adapter is intentionally disabled until a proper feed URL is configured. There is no verified public API URL for these organizations, and JANORA does not scrape private complaints or invent API access. Contact the organization to agree on data sharing, reuse rights, format, privacy, rate limits and update/removal process before configuring a feed.

- ManKiwwa (civic issues): `JANORA_MANKIWWA_URL` and optional `JANORA_MANKIWWA_TOKEN`
- City Voice (civic issues): `JANORA_CITYVOICE_URL` and optional `JANORA_CITYVOICE_TOKEN`
- Sarvodaya (volunteer opportunities): `JANORA_SARVODAYA_URL` and optional `JANORA_SARVODAYA_TOKEN`
- Voice Foundation (volunteer opportunities): `JANORA_VOICEFOUNDATION_URL` and optional `JANORA_VOICEFOUNDATION_TOKEN`
- V-Force (volunteer opportunities): `JANORA_VFORCE_URL` and optional `JANORA_VFORCE_TOKEN`
- A local NGO acting as an authorized partner: `JANORA_LOCALNGO_URL` and optional `JANORA_LOCALNGO_TOKEN`

Keep tokens in Supabase Edge Function secrets, not Vite or Git. Configure only an HTTPS endpoint you trust and have permission to use. Each partner endpoint or authorized adapter MUST return normalized JSON:
```json
{"items":[{"id":"provider-record-id","title":"Public title","summary":"Public summary","url":"https://provider.example/record","country":"LKA","district":"Gampaha","public_reuse_allowed":true,"language":"en","published_at":"2026-12-01T00:00:00Z","expires_at":null,"closed":false}]}
```
This example is a format illustration, never imported. Country, existing English district identifier, and explicit permitted reuse are required. Civic summaries are discarded. Never send private complaints, phone numbers, photos, sensitive addresses or exact coordinates. Partner title/link must be reviewed too. Source records require administrator confirmation of safety, privacy, source and reuse rights prior to approval. The importer is read-only.

## What changed

- Request submission by signed-in users, with district/category/type, source language, confirmation and rate limit.
- Private pending records; administrator moderation; owner withdrawal; public listings exclude author identity and suspended/deleted accounts.
- Public requests are information only; no direct private contacts, unsafe work coordination, or emergency response. Civic concerns should be referred to authorities. Actual volunteer activity is managed by verified organizations with existing safeguarded listing workflow.
- Prior HDX and other global feed records remain in the database and historical import runs, but are not publicly displayed or reimported. OSM is not used as a source of volunteer requests. Existing organization map views remain.
- Added confirmation checkbox for external record reuse, and repaired translation editor layout. Core new labels are translated into English/Sinhala/Tamil; user-submitted content stays in its original language, and some system messages may remain English.
- If you later deploy through GitHub/Cloudflare, add the actual HTTPS frontend origin to `JANORA_ALLOWED_ORIGINS` and Supabase Auth redirect URLs. Retain your current Git history.

## Validation

Automated tests exercise authorization, district validation, private request data, moderation confirmation, withdrawal and partner normalization using isolated fixtures. A production build was created successfully. No live partner endpoint or your actual Supabase project was accessed from this workspace; verify deployment in your own project.
