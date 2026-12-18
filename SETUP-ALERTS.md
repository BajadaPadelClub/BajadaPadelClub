# Contra Pared Club – live updates and phone alerts (corrected guide)

Your setup is already done (the test alert worked). This guide is for reference and for anyone setting up a new project.

## Where things are in the app (new layout)
| What | Where |
|---|---|
| Turn on Live view (needed for alerts) | **🏆 Results → Board → 📡 Live view & player pages → ▶ Start** |
| Send "you are up next" alerts | **☰ More → Tools → 🔔 Player alerts & live updates** (tick the box) |
| Make alert keys / test alert (platform owner) | **☰ More → Tools → 🔔 Alerts setup** |

## Part 1 – Live updates
Supabase → **Realtime → Settings**: public access must be allowed. In the app, **☰ More → Tools → Player alerts & live updates** shows 🟢 when connected.

## Part 2 – Phone alerts (one time)
1. Supabase → **SQL Editor** → run `supabase/alerts.sql` (from the earlier package) and then the permissions fix (`grant all on table public.push_subs to postgres, service_role; grant select on table public.live to service_role;`).
2. App → **☰ More → Tools → 🔔 Alerts setup → Make alert keys** → copy the 3 lines.
3. Supabase → **Edge Functions → Secrets**: add `VAPID_PUBLIC`, `VAPID_PRIVATE`, `VAPID_SUBJECT`.
4. Supabase → **Edge Functions → Deploy a new function → Via Editor**, name `notify`, paste the function code, keep Verify JWT on, Deploy.
5. App → **Send a test alert to this phone**.

## On a session night
1. **Organizer:** Results → Board → Live view → ▶ Start. Then More → Tools → tick **Send "you are up next" alerts**.
2. **Players:** open the live link → choose their name under **Follow your matches** → **🔔 Turn on alerts**.
3. **iPhone:** Safari → Share → **Add to Home Screen**, open from the icon, then turn alerts on (iOS 16.4+).
