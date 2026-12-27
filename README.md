## Bajada Padel Club website

### Files on GitHub
| File | Purpose |
|---|---|
| `index.html` | The whole app. |
| `config.js` | **Yours, not in this package.** Only the Supabase URL + anon/public key. Never a `service_role` / `sb_secret` key – the app refuses it. |
| `sw.js` | Offline cache `x3club-v10`; pages, `config.js`, `sitemap.xml`, `robots.txt` always load fresh. |
| `manifest.webmanifest`, `icons/` | Home-screen app name and icons (keep the folder name `icons`). |
| `sitemap.xml`, `robots.txt` | For search engines (see CHANGES-SECURITY-SEO.md about robots.txt location). |
| `.gitignore` | Stops `.env`, SQL setup files and exported backups from being committed. |
| `.github/workflows/security-review.yml` | AI security review + unit tests on every pull request (needs secret `CLAUDE_API_KEY`). |
| `tests/` | `node --test` (no packages), optional `python tests/e2e_browser.py`, and `sql_policy_tests.sql` for Supabase. |

The database setup script (`supabase-setup-v8-COMPLETE.sql`) stays on your computer, not on GitHub.

### Tests
- `node --test` – input validation, upload checks, permissions, XSS helpers, HTTPS, sitemap.xml, robots.txt, SEO tags.
- `python tests/e2e_browser.py` – sign-in flow, email confirmation, token storage, error screen, noindex, CLS (needs Playwright).
- `tests/sql_policy_tests.sql` – paste in Supabase SQL Editor; checks RLS and admin functions, then rolls back.

### Debugging
Add `?debug=1` to the address to see technical error details. Normal visitors only see "Something went wrong – reload".
