# JANORA V3 Google Sign-In update

This patch adds a Google OAuth option to your existing login and registration dialogs, retaining email/password authentication. The existing Supabase browser client uses PKCE, and the browser SDK handles the returned code. Existing accounts and admin roles remain unchanged. New Google accounts default to volunteer (the existing signup trigger). If a new user is shown as "New member", they can edit their display name in My profile. Organization registration still uses the existing email/password form rather than the Google shortcut.

## A. Update the existing files

Stop the Vite server, back up your existing JANORA V3 folder, and extract this patch. Copy its four files in src/ into your existing JANORA/src/ (replace api.js, app.js, i18n.js, style.css). Do not delete .env.local or .git. No new SQL migration, dependency installation or Edge Function redeployment is needed. Restart with:

    npm.cmd run dev

## B. Google Cloud configuration (you must complete this)

Official setup: https://supabase.com/docs/guides/auth/social-sign-in/auth-google

1. Open https://console.cloud.google.com/ and create or choose a project you are authorized to manage.
2. In Google Auth Platform, configure branding (JANORA, accurate support and developer email), audience (External for public sign-in, initially Testing with authorized test users), and basic data access scopes only: openid, email, profile. Do not request access to Gmail or other private data.
3. In Clients, create an OAuth client of type Web application named JANORA Web. Set Authorized JavaScript origins to your local app origin, such as http://127.0.0.1:5173 and http://localhost:5173. For public deployment later, add your real HTTPS frontend origin. Copy the callback URL from the Supabase Google provider configuration. For your existing project it is:
   
       https://zroolvunjlatwsmwjwnk.supabase.co/auth/v1/callback

   Add that exact value under Authorized redirect URIs. Do NOT use the Vite address as the Google callback.
4. Create the client. Copy Client ID and Client Secret into the Google provider settings in Supabase Authentication > Sign In / Providers > Google. Enable Google and save. The Client Secret belongs ONLY in Supabase's provider settings, not in the frontend, .env.local, GitHub or chat.
5. In Supabase Authentication > URL Configuration, set Site URL / Redirect URLs while developing to exactly http://127.0.0.1:5173/ (and http://localhost:5173/ if testing on that address). Add the actual deployed HTTPS origin when launching publicly.
6. Open JANORA, then Log in > Continue with Google. Select an authorized Google test user and complete consent. A successful return should reach the dashboard. Check Authentication > Users. Test an account you own and do not grant administrator rights to new accounts automatically.

If Google requires approval, publishing, or verification for your application, complete the applicable requirements before public use. Do not attempt to bypass any account restrictions. Official docs: https://supabase.com/docs/guides/auth/redirect-urls

## C. Optional free Gmail SMTP for limited testing

Google sign-in does not use JANORA's confirmation email quota. Email/password confirmations and password resets still use Supabase's email service and its limits. If an authorized project Gmail account supports App Passwords, configure custom SMTP in Supabase Authentication > Email / SMTP Settings with the project's sender address, JANORA sender name, smtp.gmail.com, port 587, full project email username, and its generated app password. Keep email verification enabled. Never share the password or put it into source code. If this feature is unavailable, leave the restriction intact and use the built-in service for limited testing until you have a suitable authorized sender. Gmail is not unlimited or recommended for high-volume public production email.

## D. Test and commit

Test Google log-in, existing email/password login, logout, cancelled Google login, and a new Google user remaining a volunteer. Then stage ONLY the four changed source files and this guide (if copied into your project); do not add credentials or saved dashboard pages. Push to the existing GitHub repository.

Local syntax checks, eight existing automated tests, and Vite production build passed. No live Google OAuth or SMTP credentials were provided or used; real sign-in requires your configuration and testing.
