---
title: Mobile Store Setup
sidebar_label: 📱 Mobile Store Setup
description: One-time steps to create the iOS and Android apps in App Store Connect and Google Play, create their signing keys and add the GitHub secrets the mobile deployment workflow needs.
sidebar_position: 5
---

# Mobile Store Setup

:::warning[Commutatus apps: iOS signing is already set up]
For apps in the Commutatus Apple Developer account, the signing branch (`fastlane-match-ios-signing`), the distribution certificate and the App Store Connect API key already exist, and their secrets are GitHub organization secrets. Don't create any of them again: only [register the bundle id](#1-register-the-bundle-id) and [create the app in App Store Connect](#2-create-the-app-in-app-store-connect), then run `ios beta`.

The rest of the iOS steps are for apps in another Apple Developer account, and are done once per account.
:::

Do the [shared iOS signing](#shared-ios-signing) steps once for the whole platform, and the rest once per app, before the first [store deployment](../features/mobile-app.md#store-deployment). The examples use the bundle id and application id `com.acme.ops`: use the `ios.bundle_id` and `android.application_id` from your `config/catalyst_mobile.yml`.

## Before you start

| You need                                                                             | For                     |
| ------------------------------------------------------------------------------------ | ----------------------- |
| [Apple Developer Program](https://developer.apple.com/programs/) account, Admin role | iOS                     |
| [Google Play Console](https://play.google.com/console) developer account, Admin      | Android                 |
| [Google Cloud](https://console.cloud.google.com) access                              | Android service account |
| Admin access to the app's GitHub repository                                          | Secrets                 |
| Xcode 16+, Ruby, `brew install xcodegen`                                             | iOS steps on your Mac   |
| JDK 17 (`keytool`) and the Android SDK, e.g. from Android Studio                     | Android steps           |
| `rails catalyst:mobile:sync` run and `mobile/` committed and pushed                  | Both                    |

Every command below runs from the `mobile/` folder, after `bundle install`.

## Shared iOS signing

Every app is signed from one private repository, [commutatus/better-platforms-ios-certificates](https://github.com/commutatus/better-platforms-ios-certificates), where [Fastlane match](https://docs.fastlane.tools/actions/match/) keeps the certificates and profiles, encrypted. Apps use it by default (`ios.signing_git_url` in `config/catalyst_mobile.yml`). Do these steps once, not per app.

1. Make up the match password and save it in your password manager. It locks the files in the signing repository: the first build locks them with it, and every later build needs the same password to unlock them:

   ```bash
   openssl rand -base64 32
   ```

2. Create a deploy key for CI, without a passphrase:

   ```bash
   ssh-keygen -t ed25519 -C "catalyst-mobile-signing" -f match_deploy_key -N ""
   ```

3. In the signing repository → **Settings** → **Deploy keys** → **Add deploy key**: paste `match_deploy_key.pub` and tick **Allow write access** (CI pushes the profile of each new bundle id).
4. Save the contents of `match_deploy_key` in your password manager, then delete both files.
5. Add GitHub **organization** secrets, so every app repository gets them: `FASTLANE_IOS_MATCH_PASSWORD` (the password from step 1) and `FASTLANE_IOS_MATCH_DEPLOY_KEY` (the private key). To run `ios beta` on your machine, `export FASTLANE_IOS_MATCH_PASSWORD=<password>` first.

You don't create a certificate by hand. The first `ios beta` of an Apple team creates the team's distribution certificate, and the first `ios beta` of each bundle id creates its App Store profile with that certificate.

### One branch per Apple team

A distribution certificate belongs to the Apple Developer team that created it, and signs any app of that team, but no other team's apps. Apps in one team share a branch, and so a certificate. Apps in another team (a client's own account) need a branch of their own, set in `config/catalyst_mobile.yml`:

```yaml
ios:
  bundle_id: com.acme.ops
  signing_branch: fastlane-match-ios-signing-<team id>
```

Without it, apps use `fastlane-match-ios-signing`. The team id is under **Membership details** at [developer.apple.com/account](https://developer.apple.com/account).

## iOS

### 1. Register the bundle id

1. Open [developer.apple.com/account](https://developer.apple.com/account) → **Certificates, IDs & Profiles** → **Identifiers** → **+**.
2. Select **App IDs** → **Continue** → **App** → **Continue**.
3. **Description**: your app name. **Bundle ID**: **Explicit**, `com.acme.ops`.
4. Leave the capabilities as they are → **Continue** → **Register**.

### 2. Create the app in App Store Connect

1. Open [appstoreconnect.apple.com](https://appstoreconnect.apple.com) → **Apps** → **+** → **New App**.
2. Fill in:
   - **Platforms**: iOS
   - **Name**: the name on the App Store (must be unique on the store)
   - **Primary Language**: e.g. English (U.S.)
   - **Bundle ID**: pick `com.acme.ops` from step 1
   - **SKU**: any internal id, e.g. `com.acme.ops`
   - **User Access**: Full Access
3. **Create**.

### 3. Create the App Store Connect API key

A team key works for every app of the Apple team, so create one once per team. The Commutatus team already has one, **Commutatus App**, and its three `APP_STORE_CONNECT_*` values are GitHub **organization** secrets, so skip this step for Commutatus apps. For a client's own Apple team, create one:

1. In App Store Connect → **Users and Access** → **Integrations** → **App Store Connect API** → **Team Keys**. The first time, the Account Holder has to click **Request Access** and accept.
2. **Generate API Key** (or **+**) → **Name**: `Catalyst CI`, **Access**: **Admin** → **Generate**.
3. Copy the **Issuer ID** (above the table) and the key's **Key ID**.
4. **Download** the key: `AuthKey_<key id>.p8`. Apple lets you download it only once.

### 4. Pick the signing branch

If the app is in a new Apple team, set `ios.signing_branch` to a branch of its own ([One branch per Apple team](#one-branch-per-apple-team)), then sync and commit. Otherwise skip this step. The first `ios beta` creates the app's signing files.

### 5. Add TestFlight testers

1. App Store Connect → **Apps** → your app → **TestFlight** → **Internal Testing** → **+**.
2. Name the group, keep **Enable automatic distribution** on → **Create**.
3. **Testers** → **+** → pick users of your App Store Connect team → **Add**.

## Android

### 1. Create the upload keystore

1. Create it. Use one password for both prompts; the alias is `upload`:

   ```bash
   keytool -genkeypair -v -keystore android/upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000
   ```

2. Save `android/upload.keystore` and its password in your password manager. Git ignores the file.
3. Copy the keystore as text, for the `ANDROID_KEYSTORE_BASE64` secret:

   ```bash
   base64 -i android/upload.keystore | pbcopy
   ```

### 2. Create the app in Play Console

1. Open [play.google.com/console](https://play.google.com/console) → **Home** → **Create app**.
2. Fill in **App name**, **Default language**, **App or game**: App, **Free or paid**: Free.
3. Tick the declarations → **Create app**.

### 3. Build the first bundle

```bash
ANDROID_KEYSTORE_PASSWORD=<keystore password> bundle exec fastlane android build
```

The bundle is `android/app/build/outputs/bundle/release/app-release.aab`.

### 4. Upload it and roll out to internal testing

Google only accepts automated uploads after the first one is made by hand.

1. Play Console → your app → **Test and release** → **Testing** → **Internal testing**.
2. **Testers** tab → **Create email list** → name it, add tester emails → **Save changes**. Tick the list → **Save**.
3. **Releases** tab → **Create new release**.
4. Under **App signing**, choose **Use Google-generated key** (Play App Signing; your keystore becomes the upload key).
5. **Upload** `app-release.aab` → **Next** → **Save and publish** (or **Start rollout to Internal testing**).
6. Wait until the status under the app's name reads **Internal testing**. Google's first review can take from hours to a few days.

This also completes the app's [first Android release](../features/mobile-app.md#first-android-release).

### 5. Create the Google Play service account

1. Open [console.cloud.google.com](https://console.cloud.google.com) → pick or create a project in the project picker.
2. **APIs & Services** → **Library** → search **Google Play Android Developer API** → **Enable**.
3. **IAM & Admin** → **Service Accounts** → **Create service account** → **Name**: `catalyst-play-deploy` → **Create and continue** → skip the roles → **Done**.
4. Open the service account → copy its email → **Keys** → **Add key** → **Create new key** → **JSON** → **Create**. The JSON file downloads.
5. Back in Play Console → **Users and permissions** → **Invite new users** → **Email address**: the service account email.
6. **App permissions** → **Add app** → your app → **Apply**, with:
   - View app information (read only)
   - Release to production, exclude devices, and use Play App Signing
   - Release apps to testing tracks
   - Manage testing tracks and edit tester lists
7. **Invite user** → **Send invite**.

## GitHub secrets

1. Open the repository → **Settings** → **Secrets and variables** → **Actions**.
2. **Secrets** tab → **New repository secret**, once per row. Skip the ones the organization already provides: for Commutatus apps, the three `APP_STORE_CONNECT_*` secrets.

   | Name                              | Value                                                         |
   | --------------------------------- | ------------------------------------------------------------- |
   | `APP_STORE_CONNECT_KEY_ID`        | Key ID, [iOS step 3](#3-create-the-app-store-connect-api-key) |
   | `APP_STORE_CONNECT_ISSUER_ID`     | Issuer ID, iOS step 3                                         |
   | `APP_STORE_CONNECT_PRIVATE_KEY`   | Full contents of the `.p8` file, iOS step 3                   |
   | `FASTLANE_IOS_MATCH_PASSWORD`     | Match password, [shared iOS signing](#shared-ios-signing)     |
   | `FASTLANE_IOS_MATCH_DEPLOY_KEY`           | Deploy key's private key, shared iOS signing                  |
   | `ANDROID_KEYSTORE_BASE64`         | Base64 keystore, Android step 1                               |
   | `ANDROID_KEYSTORE_PASSWORD`       | Keystore password, Android step 1                             |
   | `PLAY_STORE_SERVICE_ACCOUNT_JSON` | Full contents of the JSON key, Android step 5                 |

3. **Variables** tab → **New repository variable** → `ANDROID_KEY_ALIAS` = `upload`.

## Check the setup

1. Repository → **Actions** → **Mobile deployment** → **Run workflow**.
2. `action`: `beta`, `platform`: `both` → **Run workflow**.
3. Both jobs pass, the iOS build shows up in **TestFlight** (after Apple's processing, a few minutes) and the Android build in **Internal testing**.

## Staging apps

The [staging apps](../features/mobile-app.md#staging-apps) are separate store apps with `.staging` added to the ids (`com.acme.ops.staging`). First set their server in `config/catalyst_mobile.yml` (staging builds stop without it), sync and commit:

```yaml
staging:
  base_url: https://staging.admin.acme.com
```

Then repeat:

- **iOS** steps 1, 2 and 5 for `com.acme.ops.staging`. It shares the store app's signing branch and certificate.
- **Android** steps 2 to 4 for `com.acme.ops.staging`, with `MOBILE_ENV=staging` in front of `fastlane android build`, then add the staging app to the service account in step 5.6.

The API key, match password, keystore, service account and GitHub secrets are shared.

## Related

- [Mobile App](../features/mobile-app.md): settings, lanes and environment variables
- [fastlane match](https://docs.fastlane.tools/actions/match/)
- [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756)
