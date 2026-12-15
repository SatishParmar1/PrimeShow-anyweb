# Publishing Primeshows on Google Play

App ID `org.primeshows.primeshows` · version `1.0.0` (code 1) · target API 36 · min API 24 (Android 7.0) · phones, tablets, Android TV.

## 1. Build the upload file

1. Open `android/key.properties` and fill in `storePassword` and `keyPassword` (the passwords you chose when you made `C:\Users\Lenovo\upload-keystore.jks`). If its alias isn't `upload`, fix `keyAlias` too. Check with:
   ```
   keytool -list -keystore C:/Users/Lenovo/upload-keystore.jks
   ```
2. Run `build_release.bat` (or `flutter build appbundle --release`).
3. Upload `build\app\outputs\bundle\release\app-release.aab`.

The bundle refuses to build until every signing value is set, so a debug-signed file can't reach Play by mistake. **Back up the keystore and its passwords somewhere safe.** Without them you can't publish updates (Play App Signing can reset an upload key, but that takes a support request).

For every update, raise `version:` in `pubspec.yaml` (e.g. `1.0.1+2`). The number after `+` must go up each time.

## 2. Store listing assets (in this folder)

| Asset | File | Play requirement |
|---|---|---|
| App icon | `icon_512.png` | 512 × 512 PNG |
| Feature graphic | `feature_graphic_1024x500.png` | 1024 × 500 |
| TV banner | `tv_banner_1280x720.png` | 1280 × 720 (only if you opt in to TV) |
| Phone screenshots | **you take these** | 2–8, 16:9 or 9:16, at least 1080 px on the short side for promotion |
| TV screenshots | **you take these** | at least 1 at 1920 × 1080, needed for the TV opt-in |

Short description (80 characters max), for example: *Your favourite websites in one fast app, with a TV-friendly remote mode.*

## 3. Play Console forms

- **Privacy policy URL**: Play requires one. `https://primeshows.org/privacy` works if that page covers the app.
- **App access**: "All functionality is available without special access", unless the site needs a login to show anything. Then give reviewers a test account.
- **Ads**: "No" means the *app* shows no ads of its own. If primeshows.org shows ads inside the app, answer "Yes".
- **Data safety**: the app keeps saved links and settings only on the device and has no analytics or ad SDK, so "No data collected" fits the app itself. Websites opened inside it have their own policies.
- **Content rating (IARC)**: answer "Yes" to unrestricted internet access/browsing. If the site streams films rated A / 18+, say so.
- **Target audience**: 18+ (or 13+). Don't pick under-13 groups: a browser can't meet the Families policy.
- **Android TV**: Release › Advanced settings › Form factors › add Android TV. Google reviews TV apps separately.

## 4. New personal developer account?

Personal accounts created after November 2023 must run a **closed test with at least 12 testers for 14 days in a row** before they can apply for production. Start the closed test as soon as the first bundle is uploaded.

## 5. Review risks to sort out before submitting

1. **Streaming rights.** Play's intellectual-property policy removes apps that stream films, series, live TV or sports without licences, and reviewers of streaming apps often ask for proof. Have the licences, or a statement of how content is sourced, ready.
2. **Google sign-in disguise** (`lib/utils/sign_in.dart`). The sign-in sheet strips the web-view markers from its user agent so Google's "no embedded browsers" block doesn't trigger. Google's OAuth policy forbids that. Google can block sign-ins from the app, and it can lead to a Play policy strike. The approved route is to open provider sign-ins in Chrome Custom Tabs and return to the app with a link.
3. **Ad blocking.** An ad-blocking browser is allowed on Play. Don't name specific sites or services ("blocks YouTube ads") in the listing: that tends to draw IP complaints.
