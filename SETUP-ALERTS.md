# Contra Pared Club – live updates and phone alerts (one-time setup)

Everything below is done in the browser – no programs to install.

## What is in this package
| File | Where it goes |
|---|---|
| `index.html` | GitHub repository (replace the old one) |
| `sw.js` | GitHub repository, next to `index.html` (new or replace) |
| `supabase/alerts.sql` | Paste into Supabase → SQL Editor (do not upload to GitHub) |
| `supabase/functions/notify/index.ts` | Paste into a Supabase Edge Function called `notify` (do not upload to GitHub) |

Keep `config.js`, `manifest.webmanifest` and the `icons` folder as they are.

---

## Part 1 – Live updates (about 2 minutes)
Live updates are on by default in Supabase. The app only needs **public broadcast channels** to be allowed.

1. Supabase → your project → **Realtime** → **Settings**.
2. If you see an option that allows only private channels (or "Allow public access" is off), allow public access and save.
3. Upload `index.html` to GitHub, wait a minute, open the app and press Ctrl + Shift + R.
4. Open **Tools**: the card **Player alerts & live updates** shows 🟢 **Live updates connected** once a session is shared or you are in a club.

Nothing else is needed. If live updates are not available, the app keeps working by checking every few seconds like before.

---

## Part 2 – Phone alerts when the app is closed (about 10 minutes)

### Step 1 – Database table
Supabase → **SQL Editor** → **New query** → paste everything from `supabase/alerts.sql` → **Run**. You should see "Success".

### Step 2 – Upload the app
Upload `index.html` **and** `sw.js` to GitHub. Wait a minute, open the app, press Ctrl + Shift + R and sign in as the platform owner.

### Step 3 – Make the alert keys
App → **Tools** → card **Alerts setup (platform owner)** → **Make alert keys**.
A window shows 3 lines (`VAPID_PUBLIC`, `VAPID_PRIVATE`, `VAPID_SUBJECT`). Tap **Copy**.
The private key is shown only once and must never be sent to anyone. If you lose it, make new keys (players then turn alerts on again).

### Step 4 – Save the keys in Supabase
Supabase → **Edge Functions** → **Secrets** (or Project Settings → Edge Functions) → add 3 secrets, using the name before `=` and the value after it:
- `VAPID_PUBLIC`
- `VAPID_PRIVATE`
- `VAPID_SUBJECT` (looks like `mailto:you@gmail.com`)

### Step 5 – Create the function
Supabase → **Edge Functions** → **Deploy a new function** → **Via Editor**.
- Name: `notify` (exactly this)
- Delete the sample code, paste everything from `supabase/functions/notify/index.ts`
- Keep **Verify JWT** on → **Deploy**

### Step 6 – Test
App → **Tools** → **Send a test alert to this phone** → allow notifications. A "Test alert ✓" notification should appear within a few seconds. Try it with the app closed too.

---

## How it is used on a session night
1. **Organizer:** Matches → Share → turn on **Live view**. In **Tools**, tick **Send “you are up next” alerts to players’ phones**.
2. **Players:** open the live link → **Get an alert when you are up** → choose their name → **Turn on alerts** → allow notifications.
3. When a round starts, its players get "🎾 You are on now", and the players of the next round get "⏭ You are up next" with the court and teams. If you change the schedule, the alerts follow the new schedule.

**iPhone:** alerts work only on iOS 16.4 or newer, and only after the player opens the link in Safari → Share → **Add to Home Screen** and opens the app from the home-screen icon.

**Android / desktop Chrome, Edge, Firefox:** work directly from the browser.

## Troubleshooting
| Problem | Fix |
|---|---|
| Test says "VAPID secrets are missing" | Step 4 – check the 3 secret names |
| Test says "Sign in first" | Sign in again in the app |
| "Not your session" | Live view must be on, and the alerts must be sent from the phone that runs the session |
| No notification, no error | Check the phone allows notifications for the site; Supabase → Edge Functions → notify → Logs |
| 🟢 never appears | Part 1, step 2 |

## Limits to know before big events
- Each open phone uses one live-updates connection. Supabase plans limit how many connections can be open at once (the Free plan is small). Check **Realtime** limits for your plan before big events and upgrade if needed.
- Alerts use Edge Function calls (about one per round per session). This is very small, but it counts toward your plan's monthly limit.
