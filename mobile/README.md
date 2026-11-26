# cm-admin mobile shells

Hotwire Native apps for a cm-admin panel. Both apps fetch `<mount>/hotwire_native/<platform>` on launch,
build one tab (and one navigator) per `settings.tabs` entry, and hand the `rules` to Hotwire Native.
Everything else comes from the web pages, so DSL changes reach the apps without a store release.
See `docs-site/docs/features/mobile-app.md` for the server side.

| | iOS (`mobile/ios`) | Android (`mobile/android`) |
| --- | --- | --- |
| Library | Hotwire Native iOS 1.3.1 (Swift Package Manager) | Hotwire Native Android 1.4.1 (Gradle) |
| Project | XcodeGen `project.yml` (generated `CmAdmin.xcodeproj` is committed) | Gradle Kotlin DSL |
| Base URL | `CM_ADMIN_BASE_URL` in `Config/CmAdmin.xcconfig` (default `http://localhost:3000`), or launch with `-CmAdminBaseURL <url>` | `cmAdminBaseUrl` in `gradle.properties` (default `http://10.0.2.2:3000`, the host from the emulator), `-PcmAdminBaseUrl=<url>`, or launch with `-e baseUrl <url>` |
| Mount path | `CM_ADMIN_MOUNT_PATH` (default `/cm_admin`) | `cmAdminMountPath` (default `/cm_admin`) |
| Tab icons | SF Symbols names, as sent | Material Symbols names map to bundled `res/drawable/ic_symbol_<name>.xml` vectors; add a drawable for each new name (unknown names show `apps`) |

Both apps rebuild their tabs once the user signs in. cm-admin's sign-in forms aren't Turbo forms, so
without this the email and OTP screens stay on the first tab's back stack.

## Run locally

Start feature-app on port 3000 (`cd feature-app && bin/rails cm_admin:scss:build && bin/rails server`).

**iOS** (Xcode 16+, an iOS simulator runtime):

```bash
cd mobile/ios
xcodegen generate   # only after editing project.yml
xcodebuild -project CmAdmin.xcodeproj -scheme CmAdmin -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/CmAdmin.app
xcrun simctl launch booted com.commutatus.cmadmin
```

`script/walkthrough [output-dir]` signs in as `test@commutatus.com` (reading the OTP from the
development database with `psql`), visits an index, a show page, a new form and every tab, and
saves a simulator screenshot of each.

**Android** (Android SDK with an emulator image; JDK 17+, e.g. Android Studio's bundled JBR):

```bash
cd mobile/android
JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home" ./gradlew assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.commutatus.cmadmin/.LaunchActivity
```

To use `localhost` from the emulator (some third-party scripts, such as a Font Awesome kit, only load
on allowed domains), run `adb reverse tcp:3000 tcp:3000` and launch with `-e baseUrl http://localhost:3000`.

## Signing in locally

OTPs are stored in plain text in `otp_requests`, so after requesting one in the app:

```bash
psql -d <development database> -tAc "select otp from otp_requests r join users u on u.id = r.user_id \
  where u.email = 'test@commutatus.com' and r.status = 0 order by r.id desc limit 1"
```
