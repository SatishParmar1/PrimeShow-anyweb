# Push notifications: setup

The app registers its Firebase Cloud Messaging (FCM) token with a Google Apps
Script web app. The script keeps the tokens in a private Google Sheet, and
admins send from that Sheet. There is no server and nothing paid.

Until you finish this setup, push stays **off** and the app works as before.
Push needs both Firebase config files and the web app URL. Without them the
build still compiles: Firebase is skipped, no token is made, and no data
leaves the device.

How the code works and where its security limits are:
[`google_apps_script/README.md`](google_apps_script/README.md).

**You need:** a Google account (Workspace is better for quotas), the
[Firebase console](https://console.firebase.google.com), and for iOS an Apple
Developer account and a Mac with Xcode.

---

## 1. Firebase project

1. Create a Firebase project, or open the one you have. Push doesn't
   need Google Analytics, but usage analytics does: see
   [App analytics and crash reporting](#app-analytics-and-crash-reporting).
2. Note the **Project ID** (Project settings → General), e.g.
   `primeshows-12345`.
3. Note the **Web API key** on the same page. It's a public identifier, not a
   secret, and the script uses it only to verify ID tokens.
   If the page shows no Web API key, add a Web app to the project once.
4. **Authentication → Sign-in method → Anonymous → Enable.**
   The app has no accounts, so each install signs in anonymously. The server
   trusts only the user ID inside a verified Firebase ID token.
5. **Cloud Messaging:** open Project settings → Cloud Messaging and check that
   **Firebase Cloud Messaging API (V1)** is *Enabled*. If it isn't, enable it
   from the link there; the API is `fcm.googleapis.com` in Google Cloud. Leave
   the legacy API off: the code uses HTTP v1 only.

## 2. Android app

> **Done for project `flutterkit-a8bc8`.** `flutterfire configure --project=flutterkit-a8bc8`
> registered the Android and iOS apps and wrote `lib/firebase_options.dart`, which
> the app passes to `Firebase.initializeApp` and which is committed (it holds
> public identifiers only). `google-services.json` was also written; it stays
> gitignored and is optional. To switch projects, run
> `dart pub global activate flutterfire_cli`, then
> `flutterfire configure --project=<id> --platforms=android,ios`.

1. Project settings → **Add app → Android**.
   - Package name: `com.link.bank`.
   - The SHA-1 certificate isn't needed for FCM or anonymous sign-in.
2. Download **`google-services.json`** and save it as
   `android/app/google-services.json`.
   - The build applies the Google services plugin only when this file exists.
   - The file is in `.gitignore`. Keep it out of git (see section 9 for CI).
3. The status bar icon is `android/app/src/main/res/drawable/ic_stat_notification.xml`,
   a white play symbol. Android draws it as a single-colour silhouette, so
   replace it with a white-on-transparent brand mark if you want.
4. The app creates the notification channel `primeshows_general`
   ("New shows and updates") at startup. If you change the channel ID, change
   `AppConfig.pushChannelId`, the `default_notification_channel_id` meta-data
   in `AndroidManifest.xml`, `MainActivity.kt`, and the script's
   `ANDROID_CHANNEL_ID` property together.

## 3. iOS app (Mac and Xcode needed)

1. Project settings → **Add app → Apple**, bundle ID
   `com.link.bank`.
2. *Optional now:* `firebase_options.dart` already configures iOS. If you
   also want the native file, download **`GoogleService-Info.plist`**. In Xcode, open
   `ios/Runner.xcworkspace` and drag the file into the **Runner** group.
   Tick **Copy items if needed** and the **Runner** target.
   - Copying the file into the folder isn't enough: it must be in the target.
   - The file is in `.gitignore`.
3. **APNs key**: in the Apple Developer portal, go to Certificates, IDs &
   Profiles → Keys → **+**, tick **Apple Push Notifications service (APNs)**,
   and download the `.p8` file. Then in Firebase Project settings → Cloud
   Messaging → Apple app configuration, upload it with its **Key ID** and your
   **Team ID**.
4. In Xcode, select the Runner target → **Signing & Capabilities**:
   - Add **Push Notifications**. This creates `Runner.entitlements` with
     `aps-environment`.
   - Add **Background Modes** and tick **Remote notifications**.
     `Info.plist` already lists `remote-notification` and `fetch`.
5. Run `cd ios && pod install`, or let `flutter build ios` do it.
   - The deployment target is now **iOS 15**, because the current Firebase iOS
     SDK requires it.
   - `ios/Podfile` was added for this.
6. **Images on iOS** need a Notification Service Extension. That extension
   isn't included yet, so iOS shows notifications with images as text only.
   Android shows images without extra work.

## 4. The Google Sheet and script

1. Create a new Google Sheet, e.g. "PrimeShows Push". **Share it only with the
   people who will send.** Anyone who can edit the Sheet can read every token
   and edit the script.
2. Open **Extensions → Apps Script**.
3. Copy the files from `google_apps_script/` into the project. Each `.gs` file
   is a script file with the same name. `Sidebar.html` is an HTML file named
   `Sidebar`.
   - Or use [clasp](https://github.com/google/clasp): run `clasp clone <scriptId>`
     into a temporary folder, copy `.clasp.json` into `google_apps_script/`,
     then run `clasp push`. `.claspignore` keeps `tests/` and the README out.
4. **Project Settings → tick "Show appsscript.json manifest file in editor"**,
   then replace the manifest with `google_apps_script/appsscript.json`. It sets
   the time zone (Asia/Kolkata), the V8 runtime, the OAuth scopes, and the web
   app settings.

### Link the script to the Firebase Google Cloud project

Sending through FCM HTTP v1 uses the deployer's own OAuth token
(`ScriptApp.getOAuthToken()`) with the `firebase.messaging` scope, so no
private key exists anywhere. For that, the script has to run inside the
Firebase project's Google Cloud project:

1. In the [Google Cloud console](https://console.cloud.google.com), select the
   Firebase project and copy its **Project number** (Dashboard).
2. Configure the **OAuth consent screen** under APIs & Services → OAuth consent
   screen:
   - Workspace: pick *Internal*.
   - Consumer Gmail: pick *External*, add yourself as a user, then **Publish
     app** to *In production*.
   - While an External app is in *Testing*, its authorisation expires after 7
     days, and the scheduler triggers stop with it. An unverified app in
     production shows a warning that you click through once. That's fine for
     your own use.
3. In Apps Script, go to **Project Settings → Google Cloud Platform (GCP)
   Project → Change project** and paste the project number.
4. The Google account that deploys and sends needs permission to send. A
   project **Owner** already has it. For anyone else, grant
   **Firebase Cloud Messaging API Admin** (`roles/firebasecloudmessaging.admin`)
   under IAM & Admin → IAM.

### Script Properties

**Project Settings → Script properties → Add**. The full list with defaults is
in [`google_apps_script/README.md`](google_apps_script/README.md#script-properties).
The minimum:

| Property | Value |
| --- | --- |
| `FIREBASE_PROJECT_ID` | the Project ID from step 1 |
| `FIREBASE_WEB_API_KEY` | the Web API key from step 1 |
| `ADMIN_EMAILS` | your Google account, comma-separated if more (filled in automatically on first setup if empty) |

Never put these in cells or commit them. If you use
`FCM_AUTH_MODE=service_account` instead of linking the projects, the private
key goes in `SERVICE_ACCOUNT_PRIVATE_KEY` here. That mode is a fallback: it
creates a long-lived key you must protect and rotate.

### Initialise

1. Reload the Sheet. The **🔔 Notification Manager** menu appears.
2. Click **🔔 Notification Manager → Initialize Dashboard** and allow the
   permissions Google asks for. This step:
   - creates and styles **Users**, **Notifications**, **Notification Logs**,
     **Dashboard** and the hidden **_Queue** sheet;
   - adds you to `ADMIN_EMAILS` if it was empty;
   - installs the 5-minute scheduler trigger, which also removes log rows
     older than 90 days once a day.
3. You can run it again at any time. It doesn't delete rows, or columns that
   hold data.

## 5. Deploy the web app (the registration endpoint)

1. Apps Script → **Deploy → New deployment → Select type: Web app**.
   - Execute as: **Me**.
   - Who has access: **Anyone**.
2. Copy the **Web app URL**. It ends in `/exec`.
3. For later code changes, use **Deploy → Manage deployments → ✏️ → Version: New
   version**. That keeps the same URL. A *new deployment* gets a new URL and
   would strand installed apps.

Check it from PowerShell. An invalid ID token must come back as `unauthorized`:

```powershell
curl.exe -sL -H "Content-Type: application/json" -d '{\"schemaVersion\":1,\"action\":\"register\",\"idToken\":\"x\",\"installationId\":\"3f1c9a52-1b7e-4c3d-9f8a-2d6e5b4a7c10\",\"platform\":\"android\",\"fcmToken\":\"x\",\"appVersion\":\"1.0.0\",\"buildNumber\":\"1\",\"notificationPermission\":\"granted\"}' "https://script.google.com/macros/s/YOUR_ID/exec"
```

Expect `{"success":false,"code":"invalid_request",...}`, because the token is
too short, or `unauthorized`. An HTML page instead means the deployment isn't
set to "Anyone".

## 6. Point the app at the endpoint

Pass the URL at build time:

```powershell
flutter build appbundle --release --dart-define=PUSH_REGISTRATION_URL=https://script.google.com/macros/s/YOUR_ID/exec
```

The URL is public, not a secret, so you can instead paste it as the default
value of `AppConfig.pushRegistrationUrl` in `lib/config/app_config.dart`. The
app accepts only an `https://` URL.

## 7. Test end to end

1. Install the build on a real phone. Emulators work for Android only if they
   have Google Play services.
2. Open the app. Within a few seconds a row appears in **Users** with:
   - Platform, App Version, Build Number;
   - Notification Permission = `not_determined`;
   - Active Status ticked.
3. Open any site and go back. The app asks for notification permission once,
   on phones only, never at first launch. Allow it, and the row changes to
   `granted`.
4. Copy the row's **Installation ID** into the Script Property
   `TEST_INSTALLATION_ID`.
5. **🔔 Notification Manager → Send to All Users** opens the sidebar. Fill in a
   title and body, optionally a deep link like `https://primeshows.org/...` or
   `primeshows://...`, then **Send Test**.
6. Check that:
   - the notification arrives with the app in the background and with it
     closed;
   - with the app open, it shows as a bar inside the app with an **Open**
     button;
   - tapping it opens the deep link inside the app;
   - **Notification Logs** shows `accepted`. That means FCM took the message,
     not that the phone displayed it.
7. Turn notifications off in the app (Privacy → Push notifications). The row's
   Active Status goes off and its token is cleared.
8. Try **Schedule** with a time 10 minutes ahead (IST). It goes out within 5
   minutes of that time.

## 8. Troubleshooting

| Symptom | Likely cause |
| --- | --- |
| No row in Users | Config file missing from the build, `PUSH_REGISTRATION_URL` empty or not `https`, Anonymous sign-in disabled, or the deployment isn't "Anyone". A debug build prints `Push:` lines to the console |
| Every registration says `unauthorized` | `FIREBASE_PROJECT_ID` or `FIREBASE_WEB_API_KEY` is from another project |
| `closed` | `REGISTRATION_ENABLED` is `false` |
| Campaign `failed` with `PERMISSION_DENIED` / 403 | Script not linked to the Firebase GCP project, FCM API v1 disabled, or the account lacks the FCM Admin role |
| `SENDER_ID_MISMATCH` | The app's config files are from a different Firebase project than `FIREBASE_PROJECT_ID` |
| `THIRD_PARTY_AUTH_ERROR` (iOS) | APNs key not uploaded, or the wrong Team ID or Key ID |
| iOS gets nothing | Push Notifications capability missing, the plist not in the Runner target, or testing on a simulator without APNs |
| "Not authorised" in the sidebar | Your account isn't in `ADMIN_EMAILS` |
| Scheduled sends stopped after a week | OAuth consent screen still in *Testing* (section 4) |
| `UNREGISTERED` in logs | App uninstalled or token expired. The row is marked inactive automatically |

## 9. CI builds

The Firebase config files are gitignored. For CI (for example the GitHub
Actions iOS workflow in `.github/workflows/`):

1. Store each file base64-encoded as a repository secret.
2. Decode it into `android/app/google-services.json` or
   `ios/Runner/GoogleService-Info.plist` before `flutter build`.
3. Pass `--dart-define=PUSH_REGISTRATION_URL=...`.

Without the files, CI builds still succeed with push off.

## 10. Quotas and scale (free tiers)

| Limit | Consumer Gmail | Workspace | What it means here |
| --- | --- | --- | --- |
| UrlFetch calls / day | 20,000 | 100,000 | One per FCM message. ID token checks also use them (cached per token). `DAILY_FETCH_BUDGET` stops sending at 18,000 |
| Trigger runtime / day | 90 min | 6 h | Long campaigns run in 4.5-minute slices |
| One execution | 6 min | 6 min | Why sending is batched and resumable |
| Simultaneous executions | 30 | 30 | Busy registrations get `busy` and retry |
| Spreadsheet cells | 10 million | 10 million | Users has 13 columns, so about 750k installs at most. Logs are pruned after 90 days |
| FCM HTTP v1 | 600,000 messages / min per project | same | Not the bottleneck |
| Firebase anonymous sign-ups | about 100 / hour per IP | same | Many users behind one carrier NAT may be delayed; the app retries |

Rough capacity: a free account suits **up to about 10–15k notifications a
day**, for example 10k installs with one campaign a day.

Past that, use one of these:

- **FCM topics**: subscribe each app to a topic such as `all` or `lang_hi`. One
  request reaches every subscriber, so the Sheet needs a row per campaign, not
  per device.
- **A Workspace account**: 5× the UrlFetch quota and 4× the trigger time.
- **A small real backend** (Cloud Run or Cloud Functions) using the same
  request format. The app needs only a new `PUSH_REGISTRATION_URL`.

## 11. Before a wide launch

- **Firebase App Check** with Play Integrity and App Attest, enforced on
  Firebase Auth. It stops scripts from minting anonymous ID tokens to fill the
  Sheet with junk. Read the "Security model and its limits" section in the
  script README.
- **Data safety**: update the Play Console form and the privacy policy as
  described in [`store/PLAY_STORE.md`](store/PLAY_STORE.md).
- **Test on real devices**: Android 8 (no runtime permission), Android 13+
  (runtime prompt), and an iPhone. Cover the background, closed and
  foreground cases.

## App analytics and crash reporting

Both settings default to off. In a configured build, enable them independently under **Settings → About**. Analytics records the built-in Firebase app events and the LinkBank events `link_opened`, `link_saved` and `settings_opened` without link URLs or titles. Crashlytics records native crashes and non-fatal reports for uncaught Dart errors. Dart reports include an error type and package or SDK frames, without the exception message.

- **Android and Android TV** use the existing `android/app/google-services.json`. A configured Android build applies the Crashlytics Gradle plugin.
- **iOS** needs the matching `GoogleService-Info.plist` added to the Runner target in Xcode. Install the pods on a Mac. The Crashlytics build phase uploads symbols for configured non-debug builds.
- Enable Google Analytics for the Firebase project if it is off. Verify app events in Analytics DebugView and use a development build for a controlled Crashlytics test before releasing. The dashboard may require the app to relaunch after a native crash.
