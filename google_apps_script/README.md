# PrimeShows push notifications: Google Apps Script

This folder is the whole "backend" for push notifications. One Google Sheet
holds the device registrations. The script bound to that Sheet does three jobs:

- a web app endpoint where the app registers or deactivates its FCM token;
- the **🔔 Notification Manager** menu and sidebar, where admins send now,
  send a test, or schedule;
- time-driven triggers that send scheduled and long campaigns through
  **FCM HTTP v1** in small, resumable batches.

There is no server, Firestore, Realtime Database or paid service.
Step-by-step setup is in [`../SETUP.md`](../SETUP.md). This file covers what the
code does and where its limits are.

## Files

| File | What it does |
| --- | --- |
| `Config.gs` | Sheet names and headers, limits, statuses, Script Property defaults |
| `Security.gs` | Admin check, formula-injection guard, throttles, Firebase ID token verification, UrlFetch budget |
| `TokenManager.gs` | `doPost` registration endpoint: validate, verify, lock, upsert or deactivate |
| `FirebaseService.gs` | FCM access token, message builder, batched send, error classification |
| `NotificationManager.gs` | Validation, audiences, campaigns, the `_Queue`, sending, sidebar calls |
| `Scheduler.gs` | Sender lease, scheduled processing, continuation triggers, cancel, log pruning |
| `Dashboard.gs` | Creates and styles the sheets, builds the Dashboard cards and charts |
| `Code.gs` | `onOpen` menu, menu actions, **Initialize Dashboard** |
| `Sidebar.html` | Compose, preview, confirm and send UI |
| `appsscript.json` | Time zone (Asia/Kolkata), V8, OAuth scopes, web app settings |
| `tests/` | Node tests with in-memory mocks of the Apps Script services (not uploaded) |

## Sheets

`Initialize Dashboard` creates all of these. Don't rename the sheets or reorder
their columns; the code finds columns by header name and refuses unknown layouts.

- **Users**: Select, Installation ID, User ID, FCM Token, Platform, App Version,
  Build Number, Notification Permission, Registered At, Last Active,
  Token Updated At, Active Status, Last Notification Status. There is one row
  per app installation. **Select** is the checkbox that "Send to Selected
  Users" reads.
- **Notifications**: Notification ID, Title, Body, Image URL, Deep Link,
  Target Type, Target Value, Scheduled Date, Status, Total Recipients,
  Success Count, Failure Count, Created At, Sent At.
- **Notification Logs**: Notification ID, Installation ID, User ID, Platform,
  Status, Error Message, Timestamp. Rows older than 90 days are pruned daily.
- **Dashboard**: cards and charts built from formulas over the sheets above.
- **_Queue** (hidden): one row per recipient while a campaign is sending. It
  holds installation IDs only, never tokens, and its rows are removed when the
  campaign finishes.

## Script Properties

Set these under **Project Settings → Script properties**. Never put them in
cells or in git.

| Property | Required | Default | Meaning |
| --- | --- | --- | --- |
| `FIREBASE_PROJECT_ID` | yes | – | Firebase project ID, e.g. `primeshows-12345` |
| `FIREBASE_WEB_API_KEY` | yes (lookup mode) | – | The project's public Web API key, used only to verify ID tokens |
| `ID_TOKEN_VERIFY` | no | `lookup` | `lookup` checks with Google's Identity Toolkit. `local` checks the RS256 signature in the script and falls back to lookup if that can't run |
| `ADMIN_EMAILS` | no | first person to run setup | Comma-separated Google accounts that may send |
| `FCM_AUTH_MODE` | no | `script` | `script` uses the deployer's OAuth token. `service_account` signs a JWT with the key below |
| `SERVICE_ACCOUNT_EMAIL` | only for `service_account` | – | Service account with the FCM Admin role |
| `SERVICE_ACCOUNT_PRIVATE_KEY` | only for `service_account` | – | Its PEM private key. Prefer `script` mode so no key exists at all |
| `ANDROID_CHANNEL_ID` | no | `primeshows_general` | Must match the channel the app creates |
| `ALLOWED_LINK_HOSTS` | no | `primeshows.org` | Hosts allowed in `https://` deep links (subdomains included) |
| `APP_LINK_SCHEME` | no | `primeshows` | Custom scheme allowed in deep links |
| `TEST_INSTALLATION_ID` | no | – | Default recipient of **Send Test** |
| `MAX_INSTALLATIONS_PER_USER` | no | `10` | Active installations one Firebase user may own |
| `DAILY_FETCH_BUDGET` | no | `18000` | Soft cap on UrlFetch calls per day, below the 20,000 consumer quota |
| `REGISTRATION_ENABLED` | no | `true` | Set `false` to close the endpoint (it answers `closed`) |

## Registration endpoint

The app sends `POST <web app URL>` with JSON:

```json
{
  "schemaVersion": 1,
  "action": "register",
  "idToken": "<Firebase ID token>",
  "installationId": "<UUID v4 made on the device>",
  "platform": "android",
  "fcmToken": "<FCM registration token>",
  "appVersion": "1.4.0",
  "buildNumber": "17",
  "notificationPermission": "granted"
}
```

`action` is `register` or `deactivate`. A deactivate request needs only
`schemaVersion`, `action`, `idToken` and `installationId`. The body never
carries a user ID: the **User ID comes from the verified ID token** (`sub`).

The response is always JSON in this shape:

```json
{ "success": true, "code": "ok", "message": "Token synchronized" }
{ "success": false, "code": "rate_limited", "message": "Too many requests", "retryable": true }
```

| Code | Retryable | Meaning |
| --- | --- | --- |
| `invalid_request` | no | A field is missing, the wrong type, or the wrong format |
| `unauthorized` | no | The ID token is missing, expired, forged or for another project. The app refreshes it once and retries |
| `installation_conflict` | no | Another user owns this active installation. The app makes a new installation ID |
| `too_many_installations` | no | The user is over `MAX_INSTALLATIONS_PER_USER` |
| `forbidden` | no | Deactivating someone else's installation |
| `not_found` | no | Deactivating an unknown installation (the app treats this as done) |
| `closed` | yes | `REGISTRATION_ENABLED` is `false`; the app tries again later |
| `rate_limited`, `busy`, `server_error` | yes | Try again later with backoff |

What the endpoint does on each request:

1. Checks the global rate, the body size (8 KB at most) and every field. The
   formats are: UUID v4, FCM token characters and length, a version string,
   numeric build, known platform and permission values.
2. Applies a per-installation throttle, verifies the ID token, then applies a
   per-user throttle.
3. Takes the script lock (waiting at most 10 s, otherwise it answers `busy`),
   reads the Users sheet once, and writes the changed row once.
4. **Upsert by Installation ID**, so there are never duplicate rows. An FCM
   token that shows up on a new installation is cleared from its old row.
5. **Ownership:** a different user may take over an installation only if it is
   inactive (the owner logged out) or the request carries the row's own FCM
   token (the same device signed in as someone else).
6. Every value is written through `safeCell_`. Anything that starts like a
   formula (`= + - @`, tab, CR) gets a leading apostrophe, and control
   characters are dropped.

There is no `doGet` data (it answers `method_not_allowed`), no way to list or
download tokens, and no way to send from the endpoint.

## Sending

- **Audiences**: all, selected (the checkboxes), individual (an installation
  ID), android, ios, app version, and test. A device gets a notification only
  if it is active, has a token, and its permission is `granted` or
  `provisional`. "Selected", "individual" and "test" are fixed when the
  campaign is created, so changing a checkbox later doesn't change who a
  scheduled campaign goes to.
- **Confirmation**: the sidebar asks the server for the recipient count, shows
  it in a confirm dialog, and sends `expectedCount`. If the audience changed in
  the meantime, the send is refused.
- **Admins only**: every sidebar call and every menu action checks
  `ADMIN_EMAILS`. Other editors see the menu but get a "Not authorised" error.
- **Message**: the `notification` part has the title, body and optional image.
  The `data` part has `notification_id`, `title`, `body` and `link`. Android
  gets the channel, priority NORMAL and a 24 h TTL. APNs gets an expiration,
  sound and `mutable-content` when there is an image. Deep links must be
  `https://<allowed host>/...` or `primeshows://...`; the app checks them again
  before opening them.
- **Batches and resuming**: recipients go into `_Queue`. Each run takes a
  sender lease and sends batches of 100 with `UrlFetchApp.fetchAll`. It stops
  after about 4.5 minutes and sets a one-minute continuation trigger. A row
  marked `sending` when a run died becomes `unknown` and is **never sent again**,
  because FCM may already have accepted it.
- **Retries**: 429 and 5xx responses are retried after 15 s, 60 s, 5 min and
  15 min, honouring `Retry-After`, up to 4 attempts. Other 4xx responses fail
  once and are not retried.
- **Invalid tokens**: only a confirmed `UNREGISTERED` response (HTTP 404) marks
  the device inactive. `INVALID_ARGUMENT` is logged as a failure and the row is
  kept. **Remove Invalid Tokens** shows what it would delete and asks before
  deleting.
- **Config errors**: if every result in the first batch is the same
  configuration error (for example `PERMISSION_DENIED` or `SENDER_ID_MISMATCH`),
  the campaign stops as `failed` instead of failing for every device.
- **"Accepted" is not "delivered"**: logs say `accepted`, meaning FCM took the
  message. FCM doesn't tell this script whether the device showed it. Use
  Firebase console reports or BigQuery export if delivery data is needed.

## Scheduling

Times are entered and shown in **Asia/Kolkata**. `processScheduledNotifications`
runs every 5 minutes from a time-driven trigger created by Initialize Dashboard,
and it can also be run from the menu.

The status of a campaign moves through these values: `scheduled` →
`processing` → `completed`, `partially failed` (some accepted, some not), or
`failed` (nothing accepted). **Cancel Notification…** sets `cancelled`. A
running campaign stops after its current batch, and its remaining devices are
logged as cancelled. The sender lease means two triggers never send the same
campaign at once.

## Security model and its limits

What protects the endpoint:

- **A verified Firebase ID token on every request.** The token is checked
  against Google: signature or Identity Toolkit, `aud` = project ID,
  `iss` = `https://securetoken.google.com/<id>`, `exp`, `iat`, `auth_time` and
  `sub`. The User ID always comes from it. No static app secret is used.
- **Ownership rules**, so one user can't take over or deactivate another
  user's installation.
- **Strict validation, size limits, throttles and the formula guard.**
- **No read path**: nothing returns tokens or other rows.
- **Admin allow-list for sending**, plus warning-only protection on the sheets.

What it can't do, because a public Apps Script web app is limited:

- **The URL is public.** Anyone who finds it can call it. They still need a
  valid ID token for *your* Firebase project.
- **Anonymous accounts are cheap.** The app uses Firebase Anonymous Auth, so
  anyone can create a real ID token by calling the Firebase Auth API with the
  public API key. Firebase limits anonymous sign-ups to about 100 per hour per
  IP. Someone determined could still add junk rows. Those rows can't receive
  your notifications unless they hold a real FCM token, but they do cost sheet
  space and sending quota.
  - **Harden with Firebase App Check** (Play Integrity / App Attest) before a
    wide launch. Enforcing App Check on Firebase Auth stops scripted anonymous
    sign-ups.
  - Turn on the "delete anonymous accounts after 30 days" policy (Identity
    Platform) if it fits.
- **No client IP or headers.** `doPost` doesn't see them, so throttles are per
  installation, per user and global, not per IP.
- **The throttles are approximate.** They use `CacheService`, which can evict
  entries early. Treat them as abuse damping, not exact quotas.
- **Sheet editors can see tokens and edit this script.** Share the Sheet only
  with admins. Viewers who aren't admins can still read cells.
- **`executeAs: USER_DEPLOYING`** means the endpoint writes as you. That's
  required to write to the Sheet without each caller having access.
- **Local RS256 mode** depends on `BigInt`, which works in the V8 runtime but
  isn't documented for Apps Script. The script falls back to `lookup` when
  `BigInt` is missing.

## Quotas (free Google account / Workspace)

| Limit | Consumer | Workspace |
| --- | --- | --- |
| UrlFetch calls per day (one per FCM message, plus token checks) | 20,000 | 100,000 |
| Trigger runtime per day | 90 min | 6 h |
| One execution | 6 min | 6 min |
| Cells per spreadsheet | 10 million | 10 million |

Each FCM message is one UrlFetch call, so with the default `DAILY_FETCH_BUDGET`
of 18,000 a free account sends at most about 18,000 messages a day, fewer if
many registrations come in the same day. Trigger runtime (90 min a day) is the
other cap: measure your own sends per minute on the real Sheet. Past that, use FCM topics (one request reaches every
subscriber) or move sending to a real backend. [`../SETUP.md`](../SETUP.md) has
the details.

## Tests

The tests don't need Google: they load every `.gs` file into a Node `vm` with
in-memory mocks of SpreadsheetApp, PropertiesService, CacheService,
LockService, UrlFetchApp, ScriptApp and Utilities.

```powershell
node google_apps_script/tests/run_tests.js
```

The 33 tests cover:

- the request and response formats;
- upserts, duplicate rows and several devices per user;
- token rotation, account switching, logout and ownership;
- validation, ID token checks (lookup and local RS256) and the token cache;
- throttling, the busy lock, the formula guard, and never leaking tokens;
- sending: accepted versus delivered, `UNREGISTERED` handling, retries, crash
  safety, config-error stop, cancelling, the lease;
- scheduling in IST, frozen selections, admin-only access, the count check and
  the deep link allow-list.

The mocks only imitate Apps Script. Test against a real Sheet and Firebase
project before launch, following [`../SETUP.md`](../SETUP.md).

`tests/` is listed in `.claspignore`, so `clasp push` doesn't upload it.
