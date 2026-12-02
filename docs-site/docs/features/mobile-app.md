---
title: Mobile App (Hotwire Native)
sidebar_label: 📱 Mobile App
description: Serve your admin panel to iOS and Android Hotwire Native apps, with the tab bar and modal forms driven by the DSL.
sidebar_position: 14
---

# Mobile App (Hotwire Native)

Catalyst can back a [Hotwire Native](https://native.hotwired.dev) app for iOS and Android. The app is a thin native shell around your admin panel's web pages, so changes to your `catalyst` DSL reach the app without an App Store or Play Store release. Catalyst provides:

- **A path configuration endpoint** that tells the app which models go in its tab bar and which pages open as native modals (every new, edit, import and `form_page` custom action).
- **A native layout**: when a page is loaded inside the app, the sidebar and page title are hidden (the native tab bar and navigation bar replace them) and index tables are shown as cards.

The native shell apps aren't part of the gem. The Catalyst repository has iOS and Android shells you can copy in [`mobile/`](https://github.com/commutatus/catalyst/tree/main/mobile): they build their tab bar from this endpoint and only need your server's URL.

## Quick example

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.hotwire_native_enabled = true
end
```

```ruby
catalyst do
  mobile_tab position: 1, ios_icon: "doc.text", android_icon: "description"
end
```

The app loads its configuration from `<catalyst_engine_mount_path>/hotwire_native/ios` or `.../android` (e.g. `/catalyst/hotwire_native/ios` if you mount Catalyst at `/catalyst`).

## `mobile_tab` options

| Option         | Default                                     | Description                                                                                                       |
| -------------- | ------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| `title`        | The model's display name, pluralised        | The tab's label.                                                                                                  |
| `position`     | After the positioned tabs, in model order   | The tab's place in the tab bar, lowest first.                                                                     |
| `ios_icon`     | `square.grid.2x2`                           | An [SF Symbols](https://developer.apple.com/sf-symbols/) name.                                                    |
| `android_icon` | `apps`                                      | A [Material Symbols](https://fonts.google.com/icons) name.                                                        |

Each tab opens the model's index page.

## The path configuration

```json
{
  "settings": {
    "tabs": [{ "title": "Demo Forms", "path": "/catalyst/demo_forms", "icon": "doc.text" }]
  },
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    {
      "patterns": ["^/catalyst/demo_forms/new$", "^/catalyst/demo_forms/[^/]+/edit$"],
      "properties": { "context": "modal", "pull_to_refresh_enabled": false }
    }
  ]
}
```

- `rules` follow Hotwire Native's [path configuration](https://native.hotwired.dev/reference/path-configuration) format. On Android they also carry the `uri` of the web fragment (`hotwire://fragment/web`, or `hotwire://fragment/web/modal/sheet` for modals).
- `settings.tabs` is for your shell app to build its tab bar from.

## Things to know

- **The endpoint is public.** The app fetches it before anyone signs in, so it needs no session. It only reveals the models you gave a `mobile_tab` and the form page URLs, and every page it points to still goes through Catalyst's permissions.
- **Tabs are the same for every user.** A user who cannot open a tab's model sees the access denied page there, as in the browser.
- **Detecting the app.** Catalyst uses turbo-rails' `hotwire_native_app?` (the `Hotwire Native` user agent). The layout sets a `data-hotwire-native` attribute on `<html>`, so your own styles can target the app with `[data-hotwire-native]`.
- **Error pages work in the app.** The 401 and 403 pages load Turbo when opened inside the app, which Hotwire Native needs before it shows a page.
- **Bulk actions** are not available inside the app yet: the row checkboxes are hidden on the card view.
