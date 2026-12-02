---
title: Mobile App (Hotwire Native)
sidebar_label: 📱 Mobile App
description: Serve your admin panel to iOS and Android Hotwire Native apps, with a tab bar that follows each user's permissions and modal forms driven by the DSL.
sidebar_position: 14
---

# Mobile App (Hotwire Native)

Catalyst can back a [Hotwire Native](https://native.hotwired.dev) app for iOS and Android. The app is a thin native shell around your admin panel's web pages, so changes to your `catalyst` DSL reach the app without an App Store or Play Store release. Catalyst provides:

- **A path configuration endpoint** that tells the app which tabs the signed-in user gets and which pages open as native modals (every new, edit, import and `form_page` custom action).
- **A "More" page** that lists the whole sidebar, for panels with more entries than a tab bar can hold, and lets the user sign out.
- **A native layout**: when a page is loaded inside the app, the sidebar and page title are hidden (the native tab bar and navigation bar replace them) and index tables are shown as cards.

The native shell apps aren't part of the gem. The Catalyst repository has iOS and Android shells you can copy in [`mobile/`](https://github.com/commutatus/catalyst/tree/main/mobile): they build their tab bar from this endpoint and only need your server's URL.

## Quick example

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.hotwire_native_enabled = true
end
```

That is all: models are not enabled for the app one by one. The app loads its configuration from `<catalyst_engine_mount_path>/hotwire_native/ios` or `.../android` (e.g. `/catalyst/hotwire_native/ios` if you mount Catalyst at `/catalyst`).

## What the app shows

The app shows what the signed-in user sees in the web sidebar: every model they may open (the `index` permission, and `visible_on_sidebar`), or the entries of your custom `config.sidebar` that pass their `display_if` and permission checks.

- **The first four entries** each get a tab, in sidebar order.
- **A last "More" tab** opens `<mount_path>/hotwire_native/menu`, a page that lists the whole sidebar (groups, names and icons included) and ends with a **Logout** button, which asks for confirmation. Every signed-in user gets this tab, even with four entries or fewer: it is where the app offers sign-out. A tab bar never gets more than five tabs.
- **Custom sidebar**: a group has no page of its own, so its entries count in the group's place. Links to other sites don't get a tab; they stay on the More page.
- **Signed out**: there are no tabs, and the app shows the sign-in page. It asks for its tabs again once the user has signed in.

Each tab opens the entry's page (a model's index page, by default). Choosing which entries are pinned to the tab bar isn't supported yet: put the ones you want first in the sidebar.

## Tab icons

A native tab bar can't draw Font Awesome icons, so Catalyst translates an entry's `icon_name` into an [SF Symbols](https://developer.apple.com/sf-symbols/) name for iOS and a [Material Symbols](https://fonts.google.com/icons) name for Android. Common icons (users, calendars, files, charts, tags, …) are mapped out of the box; anything else gets a generic grid icon.

To give an icon a better match, map its Font Awesome name (without the `fa-` prefix):

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.hotwire_native_icons = {
    "rocket" => { ios: "paperplane", android: "rocket_launch" }
  }
end
```

On Android the shell also needs a drawable for each Material Symbols name it shows (see the [shells' README](https://github.com/commutatus/catalyst/tree/main/mobile)).

## The path configuration

```json
{
  "settings": {
    "tabs": [
      { "title": "Users", "path": "/catalyst/users", "icon": "person" },
      { "title": "More", "path": "/catalyst/hotwire_native/menu", "icon": "ellipsis" }
    ]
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
- A signed-out caller gets `"tabs": []` and only the first rule, so the response names no model.

## Things to know

- **The endpoint answers for the signed-in user.** It reads the same session as your web pages, through `current_user`. The app's native HTTP client doesn't share the web view's cookies by default, so a shell has to send them with this request, at launch and again after sign-in. The shells in `mobile/` do both.
- **The response is per user**, so it is sent with `Cache-Control: no-store`. A change in someone's permissions reaches their tab bar the next time the app starts or they sign in.
- **The More page works in a browser too**, where it is shown inside the normal layout.
- **Detecting the app.** Catalyst uses turbo-rails' `hotwire_native_app?` (the `Hotwire Native` user agent). The layout sets a `data-hotwire-native` attribute on `<html>`, so your own styles can target the app with `[data-hotwire-native]`.
- **Error pages work in the app.** The 401 and 403 pages load Turbo when opened inside the app, which Hotwire Native needs before it shows a page.
- **Bulk actions** are not available inside the app yet: the row checkboxes are hidden on the card view.
