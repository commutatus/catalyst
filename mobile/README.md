# Catalyst mobile shells

Hotwire Native apps for a Catalyst panel. Both apps fetch `<mount>/hotwire_native/<platform>` on launch,
build one tab (and one navigator) per `settings.tabs` entry, and hand the `rules` to Hotwire Native.
The server lists tabs for the signed-in user only (up to four sidebar entries, plus a "More" tab that
opens the full sidebar and a Logout button as a web page), so the apps send the web view's cookies with that request.
Everything else comes from the web pages, so DSL changes reach the apps without a store release.
See `docs-site/docs/features/mobile-app.md` for the server side.

| | iOS (`mobile/ios`) | Android (`mobile/android`) |
| --- | --- | --- |
| Library | Hotwire Native iOS 1.3.1 (Swift Package Manager) | Hotwire Native Android 1.4.1 (Gradle) |
| Project | XcodeGen `project.yml` (generated `Catalyst.xcodeproj` is committed) | Gradle Kotlin DSL |
| App id and name | `CATALYST_BUNDLE_ID` and `CATALYST_APP_NAME` in `Config/Catalyst.xcconfig` | `catalystApplicationId` and `catalystAppName` in `gradle.properties` |
| Base URL | `CATALYST_BASE_URL` in `Config/Catalyst.xcconfig` (default `http://localhost:3000`), or launch with `-CatalystBaseURL <url>` | `catalystBaseUrl` in `gradle.properties` (default `http://10.0.2.2:3000`, the host from the emulator), `-PcatalystBaseUrl=<url>`, or launch with `-e baseUrl <url>` |
| Mount path | `CATALYST_MOUNT_PATH` (default `/catalyst`) | `catalystMountPath` (default `/catalyst`) |
| Tab icons | SF Symbols names, as sent | Material Symbols names map to bundled `res/drawable/ic_symbol_<name>.xml` vectors; add a drawable for each new name (unknown names show `apps`) |
| Session for the tabs request | The web view's cookies (`WKWebsiteDataStore.default()`) are copied into the `URLSession` that fetches the configuration | The web view's cookies (`CookieManager`) are sent as a `Cookie` header, by `RemoteTabs` and by Hotwire's own loader |

Signed out, the configuration has no tabs and the apps show a single screen that leads to sign-in. Once
the user signs in, both apps fetch the configuration again and build that user's tabs. (Catalyst's
sign-in forms aren't Turbo forms, so this also keeps the email and OTP screens off the back stack.)
When a tab lands on a sign-in page (the user signed out from the More page, or the session expired),
both apps fetch the configuration again, which drops that user's tabs. iOS watches each tab's web view
URL for this; Android checks every completed visit.

## Run locally

Start feature-app on port 3000 (`cd feature-app && bin/rails catalyst:scss:build && bin/rails server`).

**iOS** (Xcode 16+, an iOS simulator runtime):

```bash
cd mobile/ios
xcodegen generate   # only after editing project.yml
xcodebuild -project Catalyst.xcodeproj -scheme Catalyst -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/Catalyst.app
xcrun simctl launch booted com.commutatus.catalyst
```

`script/walkthrough [output-dir]` signs in as `test@commutatus.com` (reading the OTP from the
development database with `psql`), visits an index, a show page, a new form, other tabs and the More page, and
saves a simulator screenshot of each.

**Android** (Android SDK with an emulator image; JDK 17+, e.g. Android Studio's bundled JBR):

```bash
cd mobile/android
JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" ./gradlew assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.commutatus.catalyst/.LaunchActivity
```

To use `localhost` from the emulator (some third-party scripts, such as a Font Awesome kit, only load
on allowed domains), run `adb reverse tcp:3000 tcp:3000` and launch with `-e baseUrl http://localhost:3000`.

## Signing in locally

OTPs are stored in plain text in `otp_requests`, so after requesting one in the app:

```bash
psql -d <development database> -tAc "select otp from otp_requests r join users u on u.id = r.user_id \
  where u.email = 'test@commutatus.com' and r.status = 0 order by r.id desc limit 1"
```
