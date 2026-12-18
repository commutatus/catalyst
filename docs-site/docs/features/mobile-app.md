---
title: Mobile App (Hotwire Native)
sidebar_label: 📱 Mobile App
description: Generate branded iOS and Android Hotwire Native apps for your admin panel from one settings file, with a tab bar that follows each user's permissions and modal forms driven by the DSL.
sidebar_position: 14
---

# Mobile App (Hotwire Native)

:::warning[Commutatus apps: iOS signing is already set up]
For apps in the Commutatus Apple Developer account, the signing branch (`fastlane-match-ios-signing`), the distribution certificate and the App Store Connect API key already exist, and their secrets are GitHub organization secrets. Don't create any of them again: only [register the bundle id](../deployment/mobile-store-setup.md#1-register-the-bundle-id) and [create the app in App Store Connect](../deployment/mobile-store-setup.md#2-create-the-app-in-app-store-connect), then run `ios beta`.

The rest of the iOS steps are for apps in another Apple Developer account, and are done once per account.
:::

Catalyst can back a [Hotwire Native](https://native.hotwired.dev) app for iOS and Android. The app is a thin native shell around your admin panel's web pages, so changes to your `catalyst` DSL reach the app without an App Store or Play Store release. Catalyst provides:

- **A path configuration endpoint** that tells the app which tabs the signed-in user gets and which pages open as native modals (every new, edit, import and `form_page` custom action).
- **A "More" page** that lists the whole sidebar, for panels with more entries than a tab bar can hold, and lets the user sign out.
- **A native layout**: when a page is loaded inside the app, the sidebar and page title are hidden (the native tab bar and navigation bar replace them) and index tables are shown as cards.
- **The apps themselves.** `rails catalyst:mobile:sync` generates an iOS and an Android project in your repository, with your app name, ids, icon and server, from templates that ship with the gem and a small settings file.

## Quick example

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.hotwire_native_enabled = true
end
```

```bash
rails catalyst:mobile:sync   # the first run also creates config/catalyst_mobile.yml
```

```yaml title="config/catalyst_mobile.yml"
app_name: Acme Ops
ios:
  bundle_id: com.acme.ops
android:
  application_id: com.acme.ops
base_url: https://admin.acme.com
logo: config/catalyst_mobile_logo.png
background_color: "#0B5FFF"
version: 1.0.0
build_number: 1
```

Edit the settings, run `rails catalyst:mobile:sync` again and commit `config/catalyst_mobile.yml` and the `mobile/` folder. Models are not enabled for the app one by one: the apps load their configuration from `<catalyst_engine_mount_path>/hotwire_native/ios` or `.../android` (e.g. `/catalyst/hotwire_native/ios` if you mount Catalyst at `/catalyst`).

## Settings

`config/catalyst_mobile.yml` holds everything that differs between one client's apps and another's. It has no secrets: those are [environment variables](#environment-variables).

| Setting                  | Default                                                           | What it sets                                                                                                                                           |
| ------------------------ | ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `app_name`               | Your Rails app's name                                             | The name under the app icon, on both platforms.                                                                                                        |
| `ios.bundle_id`          | `com.example.<app>`                                               | The App Store id. It can't change once the app is published.                                                                                           |
| `android.application_id` | `com.example.<app>`                                               | The Play Store id. It can't change once the app is published.                                                                                          |
| `ios.signing_git_url`    | None (required to sign iOS builds) | The private repository holding the shared iOS signing files, e.g. `git@github.com:acme/ios-certificates.git`. See [Signing](#signing).                                                                  |
| `ios.signing_branch`     | `fastlane-match-ios-signing`                                      | Its branch for the app's Apple Developer team. One branch per team.                                                                                    |
| `base_url`               | none                                                              | The server both apps load, e.g. `https://admin.acme.com`.                                                                                              |
| `ios.base_url`           | `base_url`, else `http://localhost:3000`                          | The server the iOS app loads, when it differs.                                                                                                         |
| `android.base_url`       | `base_url`, else `http://10.0.2.2:3000`                           | The server the Android app loads, when it differs. `10.0.2.2` is how the Android emulator reaches your machine.                                        |
| `mount_path`             | Where `Catalyst::Engine` is mounted in `config/routes.rb`         | The path the apps add to the base URL.                                                                                                                 |
| `logo`                   | The Catalyst logo                                                 | A 1024x1024 PNG, relative to the app's root. See [Branding](#branding).                                                                                |
| `background_color`       | `"#1A1D1F"`                                                       | A six-digit hex colour (in quotes) shown behind the logo.                                                                                              |
| `version`                | `1.0.0`                                                           | The version users see (`CFBundleShortVersionString`, `versionName`).                                                                                   |
| `build_number`           | `1`                                                               | The number the stores order uploads by (`CFBundleVersion`, `versionCode`). Only for local builds: the deploy lanes take the store's latest plus 1.     |
| `staging.base_url`       | none                                                              | The server the [staging apps](#staging-apps) load. Staging builds stop without it (or `APP_BASE_URL`).                                                 |
| `staging.app_name`       | `app_name` followed by " Staging"                                 | The name under the staging apps' icon.                                                                                                                 |
| `output_dir`             | `mobile`                                                          | Where the apps are generated, relative to the app's root.                                                                                              |
| `github_actions`         | `true`                                                            | Generate `.github/workflows/catalyst-mobile.yml` for TestFlight and Play Store deploys. The output directory must be inside the app root when enabled. |

A setting the generator doesn't know, or a value in the wrong format, stops the sync with a message naming the setting.

## Commands

| Command                       | What it does                                                                                                                                                                                                                                                                                                             |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `rails catalyst:mobile:sync`  | Generates `mobile/ios` and `mobile/android` from the gem's templates and your settings, and records what it generated in `mobile/.catalyst-mobile`. Creates `config/catalyst_mobile.yml` with defaults when it is missing. Runs `xcodegen generate` when [XcodeGen](https://github.com/yonaskolb/XcodeGen) is installed. |
| `rails catalyst:mobile:check` | Exits non-zero when the apps are out of date or were edited by hand. Changes nothing, so it suits a CI step.                                                                                                                                                                                                             |

Run the sync on your machine and commit the result. Nothing runs it for you on deploy or in CI, though both commands work unchanged in a pipeline: they need nothing beyond your app's bundle (no image tools, no Xcode).

## Branding

One logo and one colour make every icon and launch screen:

| Output                    | Made from                                                                                                                          |
| ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| iOS app icon              | The logo flattened onto the background colour (Apple rejects icons with transparency).                                             |
| iOS launch screen         | The logo, centred on the background colour.                                                                                        |
| Android adaptive icon     | The logo as the foreground layer, inset so launchers that crop to a circle or squircle show all of it, over the background colour. |
| Android 12+ splash screen | The app icon on the background colour.                                                                                             |

The logo must be a **square 1024x1024 PNG**, 8-bit RGB or RGBA (a standard export), in sRGB. Draw your mark centred with the padding you want around it (the Catalyst logo fills about half the canvas) and leave the background transparent so the background colour shows through. An opaque logo works too: it is then used as it is. The sync stops with a message if the file is missing, isn't a PNG or has another size.

## What is generated

```
config/catalyst_mobile.yml    ← yours: the settings
mobile/
  .catalyst-mobile            ← generated: checksums and the list of generated files
  README.md                   ← generated: how to build and run your apps
  ios/                        ← generated: XcodeGen project.yml, Swift sources, assets
  android/                    ← generated: Gradle project, Kotlin sources, resources
  overrides/                  ← yours, optional: replacements for generated files
```

- **Don't edit generated files.** The next sync overwrites them, and `catalyst:mobile:check` reports the edit.
- **The Xcode project isn't committed.** `mobile/ios/project.yml` is the source; `xcodegen generate` creates `Catalyst.xcodeproj`, which `mobile/ios/.gitignore` ignores. A committed project could disagree with `project.yml`; this way it can't.
- **Internal names stay `Catalyst`.** The Xcode target, the Swift module and the Kotlin package (`com.commutatus.catalyst`) are the same in every app, so the templates need no renaming. Users and the stores only see your app name, bundle id and application id. On Android this means an activity is addressed as `<application_id>/com.commutatus.catalyst.LaunchActivity`.

### Native changes of your own

- **A new file**, such as a Swift file under `mobile/ios/Catalyst/` or an Android drawable: add it next to the generated ones. The sync only writes and removes files it generated.
- **A change to a generated file**: copy it to `mobile/overrides/<same path>` (for example `mobile/overrides/android/app/build.gradle.kts`) and edit the copy. The sync uses your copy in place of the gem's template. You then own that file: a later Catalyst version won't update it, so keep overrides few.

## Staying up to date

`mobile/.catalyst-mobile` stores two SHA256 checksums: one of everything the apps were generated from (the gem's templates, your settings, the logo, your overrides) and one of the generated files. There is no version number to bump. The apps are out of date when:

- you updated Catalyst and its templates changed,
- you changed `config/catalyst_mobile.yml`, the logo, an override or where the engine is mounted,
- someone edited or deleted a generated file.

In development, Catalyst checks this on boot and prints:

```
⚠️  Mobile apps are out of date
  Run `rails catalyst:mobile:sync` and commit the changes.
```

Apps without a `config/catalyst_mobile.yml` are never checked or warned. To catch a stale `mobile/` folder before it merges, add `bundle exec rails catalyst:mobile:check` to CI.

## Build and run

`mobile/README.md` in your app has the exact commands with your ids filled in. In short:

```bash
# iOS: Xcode 16+ and XcodeGen (brew install xcodegen)
cd mobile/ios && xcodegen generate && open Catalyst.xcodeproj

# Android: Android SDK and JDK 17+
cd mobile/android && ./gradlew assembleDebug
```

With no `base_url` set, the apps load your development server on port 3000. Plain `http` is only allowed for `localhost` and `10.0.2.2`; a deployed server needs `https`.

## Store deployment

The generated `mobile/` folder includes Fastlane (`mobile/fastlane/Fastfile`). Syncing also writes a GitHub Actions workflow, `.github/workflows/catalyst-mobile.yml` (`github_actions: false` removes it). A push that changes `mobile/` runs `ios beta` and `android beta` as separate jobs, with the release notes "Improvements and bug fixes.": for the store apps from `main`, for the [staging apps](#staging-apps) from `staging`. Promoting to production is always started by hand.

| Lane              | What it does                                                                                    |
| ----------------- | ----------------------------------------------------------------------------------------------- |
| `ios beta`        | Builds, signs, uploads to TestFlight. The first time, creates the App Store profile.            |
| `ios promote`     | Sends the latest TestFlight build of `APP_VERSION` to App Store review. You release it by hand. |
| `android build`   | One time, on your machine: builds the first `.aab` to upload by hand in Play Console.           |
| `android beta`    | Builds, signs, uploads to Play internal testing.                                                |
| `android promote` | Moves the latest internal testing build to production.                                          |

Build numbers come from the stores (latest plus 1), so you never bump `build_number` for a release.

Before the first deployment, follow [Mobile Store Setup](../deployment/mobile-store-setup.md) for the one-time store, signing and GitHub secrets steps.

### Signing

|               | iOS                                                                                                                                                     | Android                                                                  |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| Signing files | Certificate, private key, App Store profile                                                                                                             | `upload.keystore`                                                        |
| Created by    | `ios beta` ([Fastlane match](https://docs.fastlane.tools/actions/match/)), the first time it runs for the team (certificate) or the bundle id (profile) | `keytool`                                                                |
| Locked with   | `FASTLANE_IOS_MATCH_PASSWORD`, the same for every app                                                                                                   | `ANDROID_KEYSTORE_PASSWORD`                                              |
| Stored in     | Branch `ios.signing_branch` of the shared `ios.signing_git_url` repository, encrypted                                                                   | GitHub secret `ANDROID_KEYSTORE_BASE64` (the file as text), never in git |

The iOS signing files are set up once for the platform, not per app ([Shared iOS signing](../deployment/mobile-store-setup.md#shared-ios-signing)). A distribution certificate signs every app of the Apple Developer team that created it, and no other team's apps, so each team has its own branch with one certificate and one App Store profile per bundle id. `ios beta` reuses the team's certificate and pushes the profile of a new bundle id, so it needs write access to the repository. The App Store Connect API key is also one per team: a team key works for every app of the team.

match only supports Apple apps, which is why the keystore lives in a secret.

### Environment variables

Required:

| Variable                          | Lanes                             | Why                                                                                       |
| --------------------------------- | --------------------------------- | ----------------------------------------------------------------------------------------- |
| `APP_STORE_CONNECT_KEY_ID`        | all iOS                           | App Store Connect login: API key id.                                                      |
| `APP_STORE_CONNECT_ISSUER_ID`     | all iOS                           | App Store Connect login: issuer id.                                                       |
| `APP_STORE_CONNECT_PRIVATE_KEY`   | all iOS                           | App Store Connect login: `.p8` file contents.                                             |
| `FASTLANE_IOS_MATCH_PASSWORD`     | `ios beta`                        | Encrypts and decrypts the iOS signing files. Passed to match as `MATCH_PASSWORD`.         |
| `FASTLANE_IOS_MATCH_DEPLOY_KEY`           | `ios beta`, GitHub only           | Private key of the signing repository's deploy key. Locally, your own SSH access is used. |
| `PLAY_STORE_SERVICE_ACCOUNT_JSON` | `android beta`, `android promote` | Google Play login: service account JSON key.                                              |
| `ANDROID_KEYSTORE_PASSWORD`       | `android build`, `android beta`   | Opens `upload.keystore`.                                                                  |
| `ANDROID_KEYSTORE_BASE64`         | `android beta`, GitHub only       | Decoded into `mobile/android/upload.keystore` before the build.                           |

Optional:

| Variable               | Default               | Why                                                                                                                                                                                       |
| ---------------------- | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `APP_VERSION`          | `version` setting     | App version, such as `1.2.0`. `ios promote` submits the latest build of it.                                                                                                               |
| `APP_BASE_URL`         | `base_url` setting    | Server the app opens (`https://host`, no path). Build lanes only.                                                                                                                         |
| `MOBILE_ENV`           | `production`          | `staging` builds the [staging apps](#staging-apps). `promote` refuses it.                                                                                                                 |
| `CHANGELOG`            | none                  | "What's new" text for TestFlight, App Store review and Play internal testing. Not used by `android promote`.                                                                              |
| `PLAY_RELEASE_STATUS`  | `completed`           | `completed` sends the build to internal testers right away. `draft` only uploads it, for you to roll out in Play Console. Needed for the [first Android release](#first-android-release). |
| `ANDROID_KEY_ALIAS`    | `upload`              | Key name inside the keystore, if created with another alias.                                                                                                                              |
| `ANDROID_KEY_PASSWORD` | the keystore password | The key's own password, if different.                                                                                                                                                     |

GitHub sets `CI` (Fastlane uses a temporary keychain).

### GitHub Actions

Add the required variables (and `ANDROID_KEY_PASSWORD` if needed) as repository secrets, and `ANDROID_KEY_ALIAS` as a variable. Then open **Actions → Mobile deployment → Run workflow**:

| Field                                   | Becomes                                                                         |
| --------------------------------------- | ------------------------------------------------------------------------------- |
| `action` (`beta`, `promote`)            | The lane.                                                                       |
| `environment` (`production`, `staging`) | `MOBILE_ENV`. Pushes use `production` from `main` and `staging` from `staging`. |
| `platform` (`both`, `ios`, `android`)   | Which jobs run: iOS on macOS, Android on Ubuntu.                                |
| `version`, `base_url`, `changelog`      | `APP_VERSION`, `APP_BASE_URL`, `CHANGELOG`.                                     |
| `android_release_status`                | `PLAY_RELEASE_STATUS`.                                                          |

Left empty, `changelog` becomes "Improvements and bug fixes.". The one-time lanes can't run in the workflow.

Other workflows can call it with `uses: ./.github/workflows/catalyst-mobile.yml` and `secrets: inherit` to upload beta builds, passing optional `environment` (default `staging`), `base_url` and `changelog` inputs.

### Staging apps

Every app also has a staging twin for testers: the same app with `.staging` added to both ids (`com.acme.ops.staging`), named "Acme Ops Staging", loading `staging.base_url`. It installs next to the store app. Without `staging.base_url` or an `APP_BASE_URL`, staging builds stop rather than point testers at production. Pushes to the `staging` branch and review app builds go to it, and `promote` refuses it, so a test build can never ship to production.

```yaml title="config/catalyst_mobile.yml"
staging:
  base_url: https://staging.admin.acme.com
```

The stores treat it as a separate app, so it needs the same one-time setup with `MOBILE_ENV=staging`: create it in App Store Connect (its first `ios beta` creates its profile), then create it in Play Console and upload the first `.aab` from `android build` by hand. The keystore, secrets and service account are shared with the store app. Like any new Android app, it needs its [first Android release](#first-android-release) made by hand before the automatic builds from `staging` work.

### First Android release

Until an app has been rolled out to testers once, Google Play only accepts **draft** releases for it, which testers can't see yet. The automatic builds from `main` and `staging` always ask for a completed release, so on a new app their Android job fails with "Only releases with status draft may be created on draft app". Nothing is uploaded, and the iOS job is unaffected.

So each Android app's first release, for the store app and for the staging app, is made by hand, once:

1. **Upload a draft.** Run the workflow by hand with `action: beta`, `platform: android` and `android_release_status: draft` (plus `environment: staging` for the staging app), or from `mobile/`:

   ```bash
   PLAY_RELEASE_STATUS=draft bundle exec fastlane android beta              # store app
   MOBILE_ENV=staging PLAY_RELEASE_STATUS=draft bundle exec fastlane android beta   # staging app
   ```

2. **Roll it out to internal testing.** In Play Console → **Testing → Internal testing**, add your testers and roll out the draft. It goes to those testers only, not to the Play Store. Google may check an app's very first rollout, which can take from a few hours to a few days.
3. **Switch to automatic builds.** Once the app's status under its name in Play Console reads **Internal testing**, leave `android_release_status` at `completed`. Every upload from then on, including the automatic ones, reaches testers right away.

If you rolled out the bundle you uploaded by hand in Play Console during the one-time setup, the app is already past this step.

### CLI

From `mobile/`, with Ruby plus Xcode and XcodeGen (iOS) or JDK 17 and the Android SDK (Android). Export the required variables, keep the keystore at `android/upload.keystore`, and pass optional ones inline:

```bash
bundle install
APP_VERSION=1.2.0 CHANGELOG="Bug fixes" bundle exec fastlane ios beta
```

The generated `mobile/README.md` lists the one-time steps Apple and Google require.

## What the app shows

The app shows what the signed-in user sees in the web sidebar: every model they may open (the `index` permission, and `visible_on_sidebar`), or the entries of your custom `config.sidebar` that pass their `display_if` and permission checks.

- **The first four entries** each get a tab, in sidebar order.
- **A last "More" tab** opens `<mount_path>/hotwire_native/menu`, a page that lists the whole sidebar (groups, names and icons included) and ends with a **Logout** button, which asks for confirmation. Every signed-in user gets this tab, even with four entries or fewer: it is where the app offers sign-out. A tab bar never gets more than five tabs.
- **Custom sidebar**: a group has no page of its own, so its entries count in the group's place. Links to other sites don't get a tab; they stay on the More page.
- **Signed out**: there are no tabs, and the app shows the sign-in page. It asks for its tabs again once the user has signed in.

Each tab opens the entry's page (a model's index page, by default). Choosing which entries are pinned to the tab bar isn't supported yet: put the ones you want first in the sidebar.

## Tab icons

Tabs show the same Font Awesome icons as the web sidebar. `rails catalyst:mobile:sync` draws an image for every icon the sidebar can show (each model's `icon_name` and every `icon_name` in `config.sidebar`), from [Font Awesome Free](https://fontawesome.com/search?ic=free) 6.7.2, the version Catalyst's web pages are built with:

- **iOS**: a template SVG in `Assets.xcassets/TabIcons/`, tinted like a system symbol.
- **Android**: a vector drawable in `res/drawable/`.

Images are named after the icon's style and name (`fa-solid fa-paper-plane` becomes `fa_solid_paper_plane`). Old Font Awesome 4 and 5 names such as `fa-th-large` are drawn as their current icon. A Pro style (light, thin, duotone) falls back to the regular or solid icon of the same name.

Changing a sidebar icon makes the generated apps out of date, like a settings change: run the sync again and ship a new build. Until users update, their app shows the native symbol described below.

### Fallback symbols

Icons only Font Awesome Pro has get no image. The app then shows an [SF Symbols](https://developer.apple.com/sf-symbols/) name on iOS and a [Material Symbols](https://fonts.google.com/icons) name on Android, which the path configuration sends with every tab. Common icons (users, calendars, files, charts, tags, …) are mapped out of the box; anything else gets a generic grid icon.

To give an icon a better match, map its Font Awesome name (without the `fa-` prefix):

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.hotwire_native_icons = {
    "rocket" => { ios: "paperplane", android: "rocket_launch" }
  }
end
```

On Android the app also needs a drawable for each Material Symbols name it shows. The generated app has one for every icon mapped out of the box; for a name you add, put an `ic_symbol_<name>.xml` vector in `mobile/android/app/src/main/res/drawable/` (a [file of your own](#native-changes-of-your-own), which the sync leaves alone).

## The path configuration

```json
{
  "settings": {
    "tabs": [
      {
        "title": "Users",
        "path": "/catalyst/users",
        "icon": "person",
        "image": "fa_solid_user"
      },
      {
        "title": "More",
        "path": "/catalyst/hotwire_native/menu",
        "icon": "ellipsis"
      }
    ]
  },
  "rules": [
    {
      "patterns": [".*"],
      "properties": { "context": "default", "pull_to_refresh_enabled": true }
    },
    {
      "patterns": [
        "^/catalyst/demo_forms/new$",
        "^/catalyst/demo_forms/[^/]+/edit$"
      ],
      "properties": { "context": "modal", "pull_to_refresh_enabled": false }
    }
  ]
}
```

- `rules` follow Hotwire Native's [path configuration](https://native.hotwired.dev/reference/path-configuration) format. On Android they also carry the `uri` of the web fragment (`hotwire://fragment/web`, or `hotwire://fragment/web/modal/sheet` for modals).
- `settings.tabs` is what the apps build their tab bar from. A tab shows its generated `image` when the app has it, and its native `icon` otherwise.
- A signed-out caller gets `"tabs": []` and only the first rule, so the response names no model.

## Things to know

- **The endpoint answers for the signed-in user.** It reads the same session as your web pages, through `current_user`. The app's native HTTP client doesn't share the web view's cookies by default, so the generated apps send them with this request, at launch and again after sign-in.
- **Users stay signed in when the app closes.** Catalyst's OTP and password sign-ins enable Devise's remember-me cookie for Hotwire Native requests. Your user model needs Devise's `:rememberable` module (already included in the [authentication setup](../access-control/authentication-otp.md#3-update-the-user-model)); adjust `config.remember_for` in your Devise initializer if the default two weeks is too short for your apps. Ordinary browser sign-ins remain browser-session sign-ins.
- **The response is per user**, so it is sent with `Cache-Control: no-store`. A change in someone's permissions reaches their tab bar the next time the app starts or they sign in.
- **The More page works in a browser too**, where it is shown inside the normal layout.
- **Detecting the app.** Catalyst uses turbo-rails' `hotwire_native_app?` (the `Hotwire Native` user agent). The layout sets a `data-hotwire-native` attribute on `<html>`, so your own styles can target the app with `[data-hotwire-native]`.
- **Error pages work in the app.** The 401 and 403 pages load Turbo when opened inside the app, which Hotwire Native needs before it shows a page.
- **Bulk actions** are not available inside the app yet: the row checkboxes are hidden on the card view.

## Related

- [Mobile Store Setup](../deployment/mobile-store-setup.md): one-time App Store Connect, Play Console and GitHub setup
- [Catalyst Config](../deployment/catalyst-config.md): the same sync-and-checksum approach, for deploy scripts
- [Hotwire Native](https://native.hotwired.dev)
