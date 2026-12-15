V35 — Coordinator and Company repair
1. In Supabase SQL Editor run sql/v35_step1_coordinator_role.sql, then separately run sql/v35_step2_portal_access.sql. Existing base schema and prior migrations must already be installed.
2. Restore your existing project URL and public anon key in js/config.js (the supplied V34 archive contained placeholders). Never use a service-role key in browser code.
3. Deploy the contents of v14site as the website root. Hard refresh and sign in again.
4. In TPO User Access ensure coordinator is active/approved; grant View applicants plus Shortlist and/or Download CVs in Coordinator Permissions. Verify company in TPO before publishing jobs.
Checks: all JS syntax, existing two mock CV tests. Live Supabase login, policies and browser workflows not verified because no configured backend was supplied.
