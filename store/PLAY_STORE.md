# Publishing LinkBank on Google Play

App ID (package name) `com.link.bank` · version `1.0.0` (code 1) · target API 36 · min API 24 (Android 7.0) · phones, tablets, Android TV.

## 1. Build the upload file

1. Open `android/key.properties` and fill in `storePassword` and `keyPassword` (the passwords you chose when you made `C:\Users\Lenovo\upload-keystore.jks`). If its alias isn't `upload`, fix `keyAlias` too. Check with:
   ```
   keytool -list -keystore C:/Users/Lenovo/upload-keystore.jks
   ```
2. Run `build_release.bat` (or `flutter build appbundle --release`).
3. Upload `build\app\outputs\bundle\release\app-release.aab`.

The bundle refuses to build until every signing value is set, so a debug-signed file can't reach Play by mistake. **Back up the keystore and its passwords somewhere safe.** Without them you can't publish updates (Play App Signing can reset an upload key, but that takes a support request).

For every update, raise `version:` in `pubspec.yaml` (e.g. `1.0.1+2`). The number after `+` must go up each time.

## 2. Store listing

The app is listed as **LinkBank**. Text for every listing field is in [LISTING.md](LISTING.md). The graphics are in this folder:

| Asset | File | Play requirement |
|---|---|---|
| App icon | `icon_512.png` | 512 × 512 PNG, full square (Play rounds the corners) |
| Feature graphic | `feature_graphic_1024x500.png` | 1024 × 500 |
| Phone screenshots | `screenshots/phone/*.png` (6) | 2–8, here 1080 × 1920 |
| Tablet screenshots | `screenshots/tablet/*.png` (2) | 1920 × 1200, for the 7- and 10-inch slots |
| TV banner | `tv_banner_1280x720.png` | 1280 × 720 (only if you opt in to TV) |
| TV screenshots | `screenshots/tv/*.png` (2) | 1920 × 1080, needed for the TV opt-in |

These, plus the launcher icon, adaptive icon layers, Android TV launcher banner and launch splash, are drawn from the app's LinkBank design code by `test/store/store_assets_test.dart`. The screenshots use made-up links on example domains, so no real site or brand appears in the listing.

Each image is a flat colour block from the palette (Midnight, Rose, Cream) with a headline, a real capture of the app in a device cropped by the edge, and one magnified piece of that same screen. Upload the phone screenshots in order 1 → 6 so the colours alternate. After a design change, regenerate everything from the project root:

```
flutter test test/store/store_assets_test.dart --dart-define=STORE_OUT=.
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Play takes the feature graphic, screenshots and TV banner only as 24-bit PNG (no alpha), so flatten them after regenerating (PowerShell, from `store`):

```
Get-ChildItem screenshots\*\*.png, feature_graphic_1024x500.png, tv_banner_1280x720.png | % { ffmpeg -loglevel error -y -i $_.FullName -pix_fmt rgb24 "$($_.FullName).tmp.png"; Move-Item -Force "$($_.FullName).tmp.png" $_.FullName }
```

The package name is `com.link.bank`. It can't change after the first upload to Play, so this is the ID the app keeps for good.

## 3. Play Console forms

- **Privacy policy URL**: Play requires one. `https://primeshows.org/privacy` works if that page covers the app.
- **App access**: "All functionality is available without special access", unless the site needs a login to show anything. Then give reviewers a test account.
- **Ads**: "No" means the *app* shows no ads of its own. If primeshows.org shows ads inside the app, answer "Yes".
- **Data safety**: Saved links stay on the device. Configured builds offer opt-in Google Analytics and Firebase Crashlytics under Settings. Review app interactions, crash diagnostics and SDK identifiers for the release disclosure. Push notifications are configured independently through Firebase Cloud Messaging and the Google Sheet under `google_apps_script/`.
  - **Data types**: "Device or other IDs". This covers the FCM registration token, the random installation ID the app makes, and the anonymous Firebase user ID. No name, email, phone, location, contacts or hardware IDs are collected. App version, build number, platform and notification permission are sent with the token, to target and troubleshoot notifications.
  - **Analytics and crash reports** (only when the user turns them on under Settings › About): "App interactions" and "Device or other IDs" (Firebase app instance ID) for **Analytics**; "Crash logs" and "Diagnostics" for **App functionality**. Answer **optional**. No link addresses or titles are sent, and the advertising ID is not used.
  - **For the notification IDs above**: **Collected**: yes. **Shared**: no; Google processes it as the app's service provider (Firebase, Google Sheets), which Play does not count as sharing. **Purpose**: App functionality (sending notifications). Not used for advertising or analytics.
  - **Encrypted in transit**: yes (HTTPS only).
  - **Optional or required**: the app registers on first launch, before the user is asked, and the user can turn notifications off under Privacy. Answer "required" unless registration is changed to wait for the user to allow notifications.
  - **Deletion**: turning notifications off marks the installation inactive and clears its token on the server. To offer full deletion, give an email or web form in the listing and privacy policy, then delete the row from the Users sheet (search by installation ID).
  - **Privacy policy**: `https://primeshows.org/privacy` must say all of the above: what is collected for notifications, why, that it is kept in Google Sheets and Firebase, how to turn it off, and how to ask for deletion.
  - **Wording**: Keep privacy and listing text accurate for the release. Explain the notification ID and the optional analytics and crash reports.
- **Content rating (IARC)**: answer "Yes" to unrestricted internet access/browsing. If the site streams films rated A / 18+, say so.
- **Target audience**: 18+ (or 13+). Don't pick under-13 groups: a browser can't meet the Families policy.
- **Android TV**: Release › Advanced settings › Form factors › add Android TV. Google reviews TV apps separately.

## 4. New personal developer account?

Personal accounts created after November 2023 must run a **closed test with at least 12 testers for 14 days in a row** before they can apply for production. Start the closed test as soon as the first bundle is uploaded.

## 5. Review risks to sort out before submitting

1. **Streaming rights.** Play's intellectual-property policy removes apps that stream films, series, live TV or sports without licences, and reviewers of streaming apps often ask for proof. Have the licences, or a statement of how content is sourced, ready.
2. **Google sign-in disguise** (`lib/utils/sign_in.dart`). The sign-in sheet strips the web-view markers from its user agent so Google's "no embedded browsers" block doesn't trigger. Google's OAuth policy forbids that. Google can block sign-ins from the app, and it can lead to a Play policy strike. The approved route is to open provider sign-ins in Chrome Custom Tabs and return to the app with a link.
3. **Ad blocking.** An ad-blocking browser is allowed on Play. Don't name specific sites or services ("blocks YouTube ads") in the listing: that tends to draw IP complaints.
