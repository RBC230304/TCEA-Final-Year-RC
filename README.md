# Training & Placement Portal — V14

This version keeps the existing T&P workflow and adds a reliable media upload path, a redesigned registration page, and dynamic job-specific CV requirements.

## Setup

1. Keep the existing Supabase project and database.
2. Do not rerun `sql/schema.sql`, `sql/schema_v2.sql`, or the older CV/onboarding patches.
3. Run only `sql/schema_v12_cv_requirements_media_fix.sql` in Supabase SQL Editor.
4. Keep the existing `js/config.js` Supabase URL and anon/publishable key.
5. Deploy the existing `admin-create-user` Edge Function as before.
6. Replace the frontend with the V12 files.

## Profile picture

Students can upload JPG/PNG/WEBP from **Student Portal → My Profile & CV**. V12 stores the image at a stable path and updates the public URL with a cache-busting query string. The V12 SQL patch also replaces the old storage policies with ownership-by-folder policies, which removes the dependency on `current_role()` for profile media uploads.

## Dynamic CV requirements

Companies can:
- choose a website CV format or upload a fillable PDF;
- select standard CV fields;
- mark fields as Required;
- add custom fields with a key, label, type and required flag;
- later edit the requirements from **My Placement Drives → CV Fields**.

TPOs can use **Job Drives & Shortlisting → CV Fields** to edit the exact required fields for any drive, and **Build CV on Website** to edit the web CV format.

Students see the job's required fields from **Search Jobs → Prepare CV**. Required information must be saved before the application or job-specific CV download is allowed.

For fillable PDFs, use form-field names that match the saved field keys (for example `FULL_NAME`, `CGPA`, `LINKEDIN`, `GITHUB`).


## V13 fixes
- Profile picture upload uses unique files, timeout/error handling, and path-based Storage policies.
- Company logo and homepage poster uploads use the same robust upload handling.
- Company Job Ad Posters now refreshes and falls back to legacy active drives that match the company name when company_id was missing on older records.
- Run `sql/schema_v13_media_ads_fix.sql` once after your existing V12 patch.


V14 fixes: student profile-picture upload self-recovers when the profile context is not yet loaded; job poster storage path now matches the authenticated company folder policy.


## V14 interface update
- Refined the public landing page and internal portal surfaces for a restrained, institutional office style.
- Standardized buttons, navigation, cards, form controls and focus states for consistent day-to-day use.
- Preserved the existing page structure, application scripts and Supabase integration.


## TPO and Coordinator Portal update (V18)
- The separate administrator page has been removed from the user-facing portal. Portal-wide controls now live inside the TPO workspace.
- Added a Coordinator Portal with TPO-controlled permissions for applicant viewing, shortlisting/status updates, and CV downloads.
- Before using coordinator access, apply `sql/coordinator_access_patch.sql` in the Supabase SQL Editor.
- Redeploy the `supabase/functions/admin-create-user` Edge Function after updating its role authorization, so TPO accounts can create coordinator accounts. Keep the service-role key only in Supabase Edge Function secrets; never in browser JavaScript.
- Coordinator CV downloads are generated from the student profile data currently available in the database. They are not a copy of an uploaded student CV unless a separate uploaded-CV field/storage workflow is configured.

## V21 – Chatbot Studio
1. Keep your existing Supabase project and configure `js/config.js` with its URL and anon key (the supplied ZIP contains placeholders).
2. Run `sql/chatbot_training_v21.sql` in Supabase SQL Editor after existing schemas. It adds a knowledge table, RLS, and a profile role/activation protection trigger. Review this trigger against any custom account workflows before production deployment.
3. Deploy the contents of `v14site` as your website root. Sign in as an active TPO/admin and open Chatbot Studio. Add a question, comma-separated alternate phrases, and answer. Test, then publish. Public visitors can read published entries; drafts are restricted to TPO/admin.
4. Matching is exact normalized question or whole keyword phrase, with longest phrase preferred; built-in FAQs remain the fallback. This is editable retrieval, not LLM training. No API key or paid AI service is needed. Do not publish personal or confidential information.
5. Verify with separate TPO and student/anonymous sessions: draft invisibility, published answer, edit, disable, delete, and denied non-TPO writes. Existing database and live browser workflows were not tested in this build.
