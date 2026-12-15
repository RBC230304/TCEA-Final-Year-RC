V32 targeted audit repairs
1. Back up the database and website. Apply sql/v32_company_applicant_access.sql in Supabase SQL Editor (required for company applicant profile access). Review with your database administrator: company access is limited to students applying to its own jobs, but profiles SELECT returns all profile columns.
2. Copy your existing public Supabase URL and anon key into js/config.js. Never use service-role keys in browser code.
3. Deploy v14site. Replace existing PDF templates if necessary; older mapping versions are automatically reanalyzed.
4. Test with separate student, TPO, company and coordinator accounts: save a changed profile, apply to an active job, shortlist, download from each portal, open PDFs and compare the values. Check unauthorized company access is denied. Test signout, approvals, notices, messaging, interviews, posters and chatbot.
Checks performed: JS syntax, HTML IDs/local references, mocked web CV rendering. No live Supabase or real browser PDF/OCR test. Arbitrary PDF mapping remains heuristic. Non-Latin characters unsupported by Helvetica are replaced with question marks. No guarantee of defect-free operation.
