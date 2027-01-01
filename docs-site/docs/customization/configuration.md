---
title: "Configuration"
sidebar_label: ⚙️ Configuration
description: "Every Catalyst.configure option \u2014 layout, models, auth, email, MCP, Hotwire Native, CSS and pagination."
sidebar_position: 1
doc_type: reference
---

# Configuration

All Catalyst global settings live in the initializer file (`config/initializers/catalyst.rb` by default) and are exposed through the `Catalyst.configure` block. The block is applied once every app initializer has run, so the file can have any name and the models it references can rely on your other initializers (Devise, constants, etc.). Changes to the block need a server restart, but model references in it are refreshed on every code reload in development.

```ruby
# config/initializers/catalyst.rb
Catalyst.configure do |config|
  config.layout = 'admin'
  config.included_models = [User, Post]
  config.project_name = 'My App'
  # ...see sections below for every option
end
```

## Quick Reference

| Option                                | Type                    | Default                                         | Description                                                                                                                                              |
| ------------------------------------- | ----------------------- | ----------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `layout`                              | `String`                | `'admin'`                                       | Name of the Rails layout used to render Catalyst pages.                                                                                                  |
| `included_models`                     | `Array<Class>`          | `[]`                                            | Models registered with Catalyst (the ones that appear in the sidebar and routes).                                                                        |
| `catalyst_models`                     | `Array<Catalyst::Model>` | `[]`                                            | Resolved `Catalyst::Model` wrappers. Populated automatically — do not set manually.                                                                       |
| `project_name`                        | `String`                | `''`                                            | Display name shown in the browser title and header.                                                                                                      |
| `sidebar`                             | `Array`                 | `[]`                                            | Custom sidebar navigation entries. When empty, the sidebar is auto-generated from `included_models`.                                                     |
| `auth_method`                         | `Symbol`                | `:otp`                                          | Authentication strategy. Valid values: `:otp`, `:password`, `:custom`.                                                                                   |
| `authenticate_with`                   | `Symbol\|Proc`          | `:authenticate_user!`                           | Controller method or proc that every admin request and export must pass.                                                                    |
| `allow_unauthenticated`               | `Boolean`               | `false`                                         | Serves the admin without signing in. Only for an admin that is meant to be public.                                                                       |
| `user_class`                          | `String\|Class`         | `'User'`                                        | The host app user model. Used by auth lookup, mentions, support tickets, and history. Accepts a class or the model name as a string.                     |
| `user_lookup`                         | `Proc`                  | email/phone lookup                              | Lambda that resolves a user from an identifier (email or phone). Override for custom lookup logic.                                                       |
| `otp_delivery_channel`                | `Symbol`                | `:email`                                        | How OTPs are delivered. Valid values: `:email`, `:phone`, `:phone_or_email`.                                                                             |
| `otp_delivery_provider`               | `Symbol\|Object`        | `nil`                                           | Phone delivery provider. `:gupshup` or any object responding to `#deliver`. Required when channel is `:phone` or `:phone_or_email`.                      |
| `otp_expiry`                          | `ActiveSupport::Duration` | `15.minutes`                                    | How long a one-time code works.                                                                                                                          |
| `otp_max_attempts`                    | `Integer`               | `5`                                             | How many times a one-time code can be tried before it stops working.                                                                                     |
| `display_role_on_sidebar`             | `Boolean`               | `true`                                          | Whether to show the current user's role on the sidebar.                                                                                                  |
| `display_date_format`                 | `String`                | `'%b %-d, %Y'`                                  | `strftime` format date pickers show values in. See [Date Format](../fields/date-format.md).                                                              |
| `display_datetime_format`             | `String`                | `'%b %-d, %Y, %-I:%M %p'`                       | `strftime` format date-time pickers show values in. See [Date Format](../fields/date-format.md).                                                         |
| `global_search_models`                | `Array<Class>`          | `[]`                                            | Models searchable from the global search bar.                                                                                                            |
| `enable_tracking`                     | `Boolean`               | `false`                                         | Loads Google Tag Manager in the layouts. Also needs `gtm_container_id`.                                                                                  |
| `gtm_container_id`                    | `String\|nil`           | `nil`                                           | Your Google Tag Manager container, e.g. `"GTM-ABC1234"`.                                                                                                 |
| `content_security_policy_mode`        | `Symbol`                | `:report_only`                                  | `:report_only`, `:enforce` or `:off`. See [Content Security Policy](#content-security-policy).                                                           |
| `content_security_policy_sources`     | `Hash`                  | `{}`                                            | Sources to add to the Content-Security-Policy.                                                                                                           |
| `enable_email_logging`                | `Boolean`               | `false`                                         | Logs every `Catalyst.send_email` delivery to the `ct_email_logs` table.                                                                                   |
| `enable_webhook_processing`           | `Boolean`               | `false`                                         | Logs incoming webhooks to `ct_webhook_events` and processes them asynchronously.                                                                         |
| `email_template_settings`             | `Hash`                  | `{ show_copyright: true, footer_content: nil }` | Default email template options (copyright footer, custom footer content).                                                                                |
| `email_unsubscribe_base_url`          | `String\|nil`           | `nil`                                           | Base URL for unsubscribe links. Falls back to `credentials[:be_url]`.                                                                                    |
| `message_id_domain`                   | `String\|nil`           | `nil`                                           | Domain used to build message IDs for email threading. Required when `thread_identifier` is a record, string or symbol.                                   |
| `hotwire_native_enabled`              | `Boolean`               | `false`                                         | Mounts the Hotwire Native path-configuration and More-page routes used by the mobile apps.                                                                |
| `hotwire_native_icons`                | `Hash`                  | `{}`                                            | Maps Font Awesome sidebar icon names to SF Symbols and Material Symbols names, for mobile tabs whose icon has no generated image.                       |
| `mcp_enabled`                         | `Boolean`               | `false`                                         | Mounts the built-in MCP server endpoint at `<mount_path>/mcp`.                                                                                           |
| `mcp_oauth_enabled`                   | `Boolean`               | `false`                                         | Lets MCP clients such as Claude sign in through OAuth instead of a PAT. Needs `mcp_enabled`.                                                             |
| `mcp_oauth_client_metadata_documents` | `Boolean`               | `true`                                          | Lets OAuth clients identify themselves with a Client ID Metadata Document instead of registering.                                                        |
| `mcp_max_inline_upload_size`          | `Integer`               | `25.megabytes`                                  | Largest file, in bytes, that MCP tools accept as a `url` or `base64` value.                                                                              |
| `mcp_system_prompt`                   | `String\|nil`           | `nil`                                           | Custom system prompt sent to MCP AI clients during the `initialize` handshake.                                                                           |
| `catalyst_ai_trusted_hosts`      | `Array<String>`         | `[]`                                            | Other hosts Catalyst AI replies may show images from, such as your file storage. Links to any host work either way.                       |
| `catalyst_ai_limits`                  | `Hash`                  | See [Limits](../features/catalyst-ai.md#limits) | Per-user usage limits for Catalyst AI. `nil` turns a limit off.                                                                                         |
| `catalyst_ai_save_request_payloads`   | `Boolean`               | `false`                                         | Saves each Catalyst AI model request, without tool results, on its LLM Usage record.                                                                    |
| `layout_css_files`                    | `Array<String>`         | `[]`                                            | Extra host-app SCSS files compiled into the Catalyst CSS bundle.                                                                                         |
| `stylesheet_import_paths`             | `Array<String>`         | `[]`                                            | Extra directories the Sass compiler searches when resolving `@import`/`@use` in bundled SCSS. Useful for exposing stylesheet directories from Ruby gems. |
| `font_awesome`                        | `Symbol`                | `:auto`                                         | `:auto`, `:free` or `:pro`. Which Font Awesome build Catalyst serves. See [Icons](#icons-font-awesome).                                                   |
| `font_awesome_styles`                 | `Array<Symbol>\|nil`     | `nil`                                           | Font Awesome styles to bundle. `nil` bundles solid, regular and brands (plus light, thin and duotone with Pro).                                          |
| `count_threshold`                     | `Integer\|nil`          | `50_000`                                        | Minimum planner row estimate before index pages skip the exact `COUNT` and show an estimated total with a `+` suffix. `nil` disables estimation.         |
| `import_limits`                       | `Hash`                  | See below                                       | Largest file, unzipped size and row count, and the file types, that imports accept. Set a limit to `nil` to turn it off.                               |
| `cron_jobs`                           | `Catalyst::CronJobs`    | Catalyst's own jobs                             | The rake tasks and job classes that cron jobs may run. See [Cron Jobs](../features/cron-jobs.md#registering-jobs).                                       |
| `default_phone_country`               | `String`                | `'us'`                                          | ISO country code that phone fields start with. See below.                                                                                                |

## Layout & Branding

### `layout`

Name of the Rails layout used to render Catalyst pages. Defaults to `'admin'`.

```ruby
config.layout = 'admin'
```

### `project_name`

Shown in the browser title and the Catalyst header. Commonly wired to your Rails project settings:

```ruby
config.project_name = Rails.configuration.x.project_settings.name
```

### `sidebar`

When provided, replaces the auto-generated sidebar with custom navigation entries. When left empty (default), Catalyst builds the sidebar from `included_models`, filtered by the current user's policies.

```ruby
config.sidebar = [
  { label: 'Dashboard', path: '/dashboard', icon: 'fa-solid fa-gauge' },
  { label: 'Users', path: '/catalyst/users', icon: 'fa-solid fa-users' }
]
```

### `display_role_on_sidebar`

When `true` (default), the current user's role name is displayed on the sidebar. Set to `false` to hide it.

```ruby
config.display_role_on_sidebar = false
```

## Models

### `included_models`

The list of ActiveRecord models that Catalyst should register. Each model must have a corresponding `Catalyst::<Model>` concern with a `catalyst` DSL block. Only models listed here appear in the sidebar, routes, and MCP tool discovery.

```ruby
config.included_models = [User, Post, Catalyst::Role, ApiToken]
```

> Generator-based features (scheduler, support tickets, etc.) will prompt you to add their models here.

### `catalyst_models`

This is a runtime-populated collection of `Catalyst::Model` wrappers built from `included_models`. **Do not set this manually** — it is managed by Catalyst during boot.

### `global_search_models`

Models that should be searchable from the global search bar in the header. The first three are surfaced as quick links in the search dropdown.

```ruby
config.global_search_models = [User, Post]
```

## Authentication

### `auth_method`

Controls which login flow Catalyst renders. Valid values are `:otp` (default), `:password`, and `:custom`. Setting an invalid value raises `ArgumentError`.

```ruby
config.auth_method = :password
```

- `:otp` — identifier-based OTP login. The user enters their email or phone and receives a one-time code.
- `:password` — identifier + password login.
- `:custom` — host app provides its own authentication flow. Catalyst does not register its Devise strategy.

The chosen method also toggles password-related UI (e.g. "forgot password" links are only shown for `:password`).

See [OtpAndAuth](../access-control/authentication-otp.md) for the full setup guide including migration from host-app controllers to the gem.

### `authenticate_with`

Every controller that serves the admin calls this before it handles a request, including when the host app has its own `Catalyst::ApplicationController`. Defaults to `:authenticate_user!`, which Devise defines for a `User` model. Set it when your app signs users in another way:

```ruby
config.authenticate_with = :authenticate_admin_user!
# or a proc, run in the controller
config.authenticate_with = -> { redirect_to main_app.login_path unless Current.user }
```

If the method doesn't exist, requests raise `Catalyst::AuthenticationNotConfiguredError` instead of serving the page.

### `allow_unauthenticated`

Turns the check above off. Anyone who can reach the app can then open the admin, so leave it `false` unless the admin is meant to be public. It has no effect on `before_action`s in your own controllers.

```ruby
config.allow_unauthenticated = true
```

### `user_class`

The host app's user model. Defaults to `'User'` and is lazily constantized, so it can be set before the model is loaded or after a Rails code reload. Pass either the class or its name as a string.

```ruby
config.user_class = 'AdminUser'
# or
config.user_class = AdminUser
```

This value is used by the default `user_lookup`, the support-ticket @mentions model, the history page (`whodunnit` resolution), and any other Catalyst feature that needs to talk to the user table. Changing it avoids hardcoded `::User` references.

### `user_lookup`

A lambda that resolves a user from an identifier string (email or phone). The default lookup tries `config.user_class.find_by(email:)` first, then falls back to a `LIKE` match on `phone_number` using the trailing digits.

```ruby
config.user_lookup = lambda { |identifier|
  AdminUser.find_by(email: identifier) || AdminUser.find_by(phone_number: identifier)
}
```

The lambda is called by the Devise strategy and the `OtpSessions` concern. Override it to customize lookup logic (e.g. normalized phone formats).

### `otp_delivery_channel`

Controls how OTP codes are delivered. Valid values: `:email` (default), `:phone`, `:phone_or_email`. Setting an invalid value raises `ArgumentError`.

```ruby
config.otp_delivery_channel = :phone_or_email
```

- `:email` — sends OTP via email only (using `Catalyst::DeliveryProviders::Email`).
- `:phone` — sends OTP via the configured `otp_delivery_provider` only.
- `:phone_or_email` — the login screen shows a toggle between phone and email login. A phone field (with country-code selector) is shown by default, with a "Use email instead" link to switch to an email field (and a "Use phone instead" link to switch back). OTP delivery follows the chosen identifier: phone numbers are sent via the phone provider only, emails via email only.

### `otp_expiry`

How long a one-time code works after it is sent. The sign-in email shows this time. If you send codes by phone, update the time in your message template too.

```ruby
config.otp_expiry = 10.minutes
```

### `otp_max_attempts`

How many times a one-time code can be tried. After that the code stops working, and the user has to request a new one.

```ruby
config.otp_max_attempts = 3
```

Attempts are counted in `Rails.cache`. In production, use a cache store shared by all processes, such as Redis or Solid Cache.

### `otp_delivery_provider`

The provider used for phone-based OTP delivery. Accepts a Symbol (resolved to a class under `Catalyst::DeliveryProviders`) or any object responding to `#deliver(user:, otp:, template:)`.

```ruby
# Using the built-in Gupshup provider
config.otp_delivery_provider = :gupshup
```

The gem ships with `Catalyst::DeliveryProviders::Gupshup` for WhatsApp OTP delivery. Gupshup credentials are read from `Rails.application.credentials[:gupshup]` and should include `:api_key`, `:source_number`, and `:templates` (a hash mapping template names to Gupshup template IDs).

To use a custom provider, pass any object that responds to `#deliver`:

```ruby
class MySmsProvider
  def deliver(user:, otp:, template:)
    # send SMS via your provider
  end
end

config.otp_delivery_provider = MySmsProvider.new
```

## Date & Time Formatting

### `display_date_format` and `display_datetime_format`

Ruby `strftime` format strings the date and date-time pickers use across index and form views. Date-time pickers use a 12-hour clock with an AM/PM toggle. See [Date Format](../fields/date-format.md) for every supported directive.

```ruby
config.display_date_format = "%d/%m/%Y"                # e.g. "06/08/2026"
config.display_datetime_format = "%b %-d, %Y %I:%M %p"   # e.g. "Aug 6, 2026 02:30 PM"
```

> These only affect the picker UI; forms still submit ISO values. Use the `format:` option on individual `column`/`field` declarations to override how stored values are rendered on index and show pages.

## Email

### `enable_email_logging`

When `true`, every email sent via `Catalyst.send_email` is recorded in the `ct_email_logs` table with delivery status, recipients, failure reasons, and record association. Disabled by default.

```ruby
config.enable_email_logging = true
```

To set up the required table:

```bash
rails g catalyst:add_email_logs
rails db:migrate
```

See [Email](../features/email.md) for the full email sending API.

### `email_template_settings`

Default options applied to every email template unless overridden per-call:

```ruby
config.email_template_settings = {
  show_copyright: true,       # render the © footer
  footer_content: 'Acme Inc.' # custom HTML/text shown above the copyright
}
```

Both keys can be overridden on individual `Catalyst.send_email` calls via the `email_template_settings:` argument.

### `message_id_domain`

Domain for the message IDs that thread related emails together. Set it before passing a record, string or symbol as `thread_identifier` to `Catalyst.send_email`; without it, the call raises an error. A full message ID, such as `"<thread-42@example.com>"`, doesn't need it.

```ruby
config.message_id_domain = "ct-message-ids.example.com"
```

## Webhooks

### `enable_webhook_processing`

When `true`, every webhook received by a `Catalyst::WebhooksController` subclass is logged to the `ct_webhook_events` table and processed asynchronously. When `false` (default), requests are authenticated and processed but no event record is created. In both cases, subclasses must override `authenticate_webhook`; until they do, every request is rejected with `401`.

```ruby
config.enable_webhook_processing = true
```

See [Webhooks](../features/webhooks.md) for the full pipeline, including deduplication and retries.

## Tracking

### `enable_tracking` and `gtm_container_id`

When `enable_tracking` is `true` and `gtm_container_id` is set, Catalyst adds the Google Tag Manager snippets to the layout head and body. Catalyst has no default container: with tracking on and no ID, nothing is loaded and a warning is logged at boot.

Anyone who can edit the container can run scripts in your admin panel, so use a container your team controls.

Catalyst pushes these values to `dataLayer` before the GTM loader runs, so tags firing on the container-loaded event can read them. They keep data separable when several apps share a container:

| Key           | Value                                                                                                                                         |
| ------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| `projectName` | `config.project_name`, prefixed with `[DEV] ` or `[STG] ` outside production. Filter on it to separate apps and to drop non-production data. |
| `userId`      | `"<project_name>:<user id>"` (for example `"Acme:42"`), so the same id in two apps counts as two users. Left out when nobody is signed in.     |

```ruby
config.enable_tracking = true
config.gtm_container_id = "GTM-ABC1234"
```

## Content Security Policy

Catalyst sends a [Content-Security-Policy](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CSP) with its admin, sign-in, password reset, unsubscribe and access denied pages. It limits where scripts, images and requests can come from, so injected content can do less harm.

If your app sets its own policy with `config.content_security_policy` in Rails, Catalyst keeps yours and doesn't send its own.

### `content_security_policy_mode`

| Value          | What it does                                                                         |
| -------------- | ------------------------------------------------------------------------------------ |
| `:report_only` | Default. Blocks nothing. Violations show in the browser console.                     |
| `:enforce`     | Blocks everything the policy doesn't allow.                                          |
| `:off`         | Sends no policy.                                                                     |

### `content_security_policy_sources`

Adds sources to Catalyst's defaults. Keys are Rails' directive names and values are one source or a list:

```ruby
config.content_security_policy_sources = {
  img_src: ["https://images.example.com"],
  connect_src: ["https://api.example.com"],
  report_uri: "/csp-reports"
}
```

Catalyst already allows your app, its `asset_host` when that is a string, the default Active Storage service, the hosts of your logo, favicon and login image, and Google Tag Manager when it is on. Add the hosts of any other storage service, outside images, and tags loaded by Google Tag Manager.

Inline scripts in your own views need the nonce, and inline handlers such as `onclick` are not allowed:

```slim
= javascript_tag nonce: true do
  | console.log("Hello");
```

## Hotwire Native mobile apps

Catalyst can back generated iOS and Android [Hotwire Native](../features/mobile-app.md) shells. These two settings control the server-side mobile configuration; the apps' name, ids, server URL, logo and output directory live separately in `config/catalyst_mobile.yml` and are applied by `rails catalyst:mobile:sync`.

### `hotwire_native_enabled`

When `true`, Catalyst draws the routes the mobile apps need:

- `GET <mount_path>/hotwire_native/ios` and `GET <mount_path>/hotwire_native/android` — the signed-in user's tab configuration and the rules that decide which pages open as native modals.
- `GET <mount_path>/hotwire_native/menu` — the mobile **More** page, which lists the full sidebar and logout action.

Defaults to `false`; enable it before using the generated mobile apps.

```ruby
config.hotwire_native_enabled = true
```

### `hotwire_native_icons`

Mobile tabs show images of the sidebar's Font Awesome icons, generated by `rails catalyst:mobile:sync`. Icons that only Font Awesome Pro has get no image, so Catalyst also translates sidebar icon names to SF Symbols on iOS and Material Symbols on Android. Common icons are mapped by default; use this setting to add or override mappings. Keys are Font Awesome icon names without the `fa-` prefix.

```ruby
config.hotwire_native_icons = {
  'rocket' => { ios: 'paperplane', android: 'rocket_launch' }
}
```

Unmapped icons use a generic grid icon. On Android, a custom Material Symbols name also needs a matching `ic_symbol_<name>.xml` drawable in the generated app. See [Fallback symbols](../features/mobile-app.md#fallback-symbols).

## MCP Server

Catalyst ships with a built-in [Model Context Protocol](https://modelcontextprotocol.io) server that exposes your admin-registered models to AI clients. See [McpServer](../features/mcp-server.md) for the full setup guide.

### `mcp_enabled`

When `true`, the MCP Rack endpoint is mounted at `<catalyst_engine_mount_path>/mcp` and models with `mcp_actions` in their DSL block become available as `list`/`show` tools. Defaults to `false`.

```ruby
config.mcp_enabled = true
```

### `mcp_oauth_enabled`

When `true` (and `mcp_enabled` is `true`), Catalyst serves the OAuth 2.1 endpoints that let MCP clients such as Claude connect by signing in through the browser. Run `rails generate catalyst:add_mcp_oauth` first. See [Let clients sign in with OAuth](../features/mcp-server.md#6-optional-let-clients-sign-in-with-oauth). Defaults to `false`.

```ruby
config.mcp_oauth_enabled = true
```

### `mcp_oauth_client_metadata_documents`

When `true`, the OAuth server advertises Client ID Metadata Document (CIMD) support, so clients such as Claude use an `https` URL as their `client_id` instead of registering a new client on every connection. Catalyst fetches those documents directly, without a proxy. Set it to `false` if your servers can't make outbound `https` requests; clients then fall back to Dynamic Client Registration. See [Let clients sign in with OAuth](../features/mcp-server.md#6-optional-let-clients-sign-in-with-oauth). Defaults to `true`.

```ruby
config.mcp_oauth_client_metadata_documents = false
```

### `mcp_max_inline_upload_size`

The largest file, in bytes, that an MCP create, update or action tool accepts as a `url` or `base64` value. Larger files go through the `file_upload_request` tool, which uploads straight to storage.

```ruby
config.mcp_max_inline_upload_size = 50.megabytes
```

Base64 files sent to the `/mcp` endpoint are also limited by its 4 MB request size, so they can be about 3 MB at most whatever this is set to.

### `mcp_system_prompt`

A custom system prompt sent to the AI client during the MCP `initialize` handshake. This is the right place to inject domain-specific knowledge, business semantics, and known limitations the AI should respect.

```ruby
config.mcp_system_prompt = <<~PROMPT
  You are reading records from the Acme Platform via MCP tools.

  Data model notes:
  - `assignee` is the current owner of a work item, not the original creator.
  - `internal_feedback_rating` is unused; QA ratings live inside each work
    item's history and cannot be bulk-aggregated through MCP tools.

  Best practices:
  - Use aggregate tools for counts/sums/averages instead of listing all rows.
  - Use `fetch_options` to resolve select filter values before filtering.
PROMPT
```

When left `nil` (default), the server falls back to a generic one-line instruction. Keep the prompt focused on semantic guidance — avoid pasting the full schema, which the AI can already discover through `list_models` and tool schemas.

### `catalyst_ai_trusted_hosts`

Hosts that [Catalyst AI](../features/catalyst-ai.md) replies treat as the app's own. Replies show images only from the app's own host and these hosts, so list the host your files are served from if it is different, such as an S3 bucket or a CDN.

```ruby
config.catalyst_ai_trusted_hosts = ["files.example.com"]
```

Links to any host work. Links to other hosts show the host after the link text, such as `Report (example.org)`, so a link can't hide where it goes; links to these hosts don't.

The app's own host comes from `credentials[:be_url]` and the host in `default_url_options`. Subdomains must be listed separately.

### `catalyst_ai_limits`

Per-user usage limits for Catalyst AI. Set only the ones you want to change; see [Limits](../features/catalyst-ai.md#limits) for the names and defaults. An unknown name raises an error.

```ruby
config.catalyst_ai_limits = {cost_per_day: 250, messages_per_minute: nil}
```

### `catalyst_ai_save_request_payloads`

Saves each request sent to the model on its LLM Usage record, to help with debugging. Tool results are replaced with `[REDACTED]`, but the saved request still contains the user's conversation. Defaults to `false`.

```ruby
config.catalyst_ai_save_request_payloads = true
```

## Icons (Font Awesome)

Catalyst serves Font Awesome from your app's own assets. `assets:precompile` builds `catalyst/fontawesome.css` and copies the webfonts next to it, so pages load no script from Font Awesome's CDN and don't count against a kit's page views.

By default it builds [Font Awesome Free](https://fontawesome.com/search?ic=free). To use Pro, give the build your [Pro package token](https://docs.fontawesome.com/web/setup/packages) in `FONTAWESOME_PACKAGE_TOKEN`. Catalyst then installs `@fortawesome/fontawesome-pro` (the same version as Free) into `tmp/catalyst_fontawesome` and builds from it. The token is only read during the build: npm reads it from the environment, and it's never written to disk or sent to browsers.

| Build has `FONTAWESOME_PACKAGE_TOKEN` | `font_awesome` | Result                     |
| ------------------------------------- | -------------- | -------------------------- |
| No                                    | `:auto`        | Free                       |
| Yes                                   | `:auto`        | Pro                        |
| Either                                | `:free`        | Free                       |
| No                                    | `:pro`         | The build fails            |
| Yes                                   | `:pro`         | Pro                        |

Set `:pro` when your app uses Pro icons, so a missing token fails the deploy instead of shipping Free.

Because the choice is made when assets are built, the token must be available to `assets:precompile`, for example as a CI secret or a Docker build secret. A runtime-only environment variable doesn't switch anything.

```dockerfile title="Dockerfile"
RUN --mount=type=secret,id=FONTAWESOME_PACKAGE_TOKEN,env=FONTAWESOME_PACKAGE_TOKEN \
    SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile
```

### `font_awesome`

```ruby
config.font_awesome = :pro # or :auto (default), :free
```

### `font_awesome_styles`

Pro has many styles, and each adds its fonts to your assets. List only the ones your app uses:

```ruby
config.font_awesome_styles = %i[solid regular light brands]
```

A Free build ignores Pro-only styles. Classes such as `fa-light` or `fa-duotone` then show Free's solid icon of the same name. The few Pro-only icons Catalyst's own pages use (such as `fa-sidebar` and `fa-grip-dots-vertical`) get a similar Free icon; any other icon only Pro has shows nothing.

## CSS Bundling

### `layout_css_files`

Extra SCSS files from the host app (`app/assets/stylesheets/`) that should be compiled into the Catalyst CSS bundle. Each entry is a filename relative to `app/assets/stylesheets/`.

```ruby
config.layout_css_files = ['application.scss', 'theme_overrides.scss']
```

This is used by the Catalyst CSS bundler (`Catalyst::CssBundler`) when building the Tailwind/Sass output. Each file is compiled to `app/assets/builds/<name>.css`.

### `stylesheet_import_paths`

Extra directories the Sass compiler should search when resolving `@import`/`@use` directives in the bundled stylesheets. This is commonly used to expose stylesheet directories from Ruby gems so SCSS can find their partials.

```ruby
config.stylesheet_import_paths = [
  "#{Gem.loaded_specs['bootstrap'].full_gem_path}/assets/stylesheets",
  "#{Gem.loaded_specs['intl-tel-input-rails'].full_gem_path}/app/assets/stylesheets"
]
```

These paths are passed to the Sass compiler as `--load-path=<path>` flags and are combined with the default `layout_css_files` build.

## Imports

### `import_limits`

Limits for files uploaded to an [import page](../actions/importer.md). Limits you leave out keep their default, and `nil` turns one off.

| Limit                   | Default                | Description                                                               |
| ----------------------- | ---------------------- | ------------------------------------------------------------------------- |
| `max_file_size`         | `20.megabytes`         | Largest file, checked on upload.                                          |
| `allowed_extensions`    | `%w[csv tsv xls xlsx]` | Lowercase file extensions, without the dot, checked on upload.            |
| `max_uncompressed_size` | `200.megabytes`        | Largest total size of an XLSX file once unzipped, checked before parsing. |

```ruby
config.import_limits = {max_file_size: 50.megabytes, max_uncompressed_size: 500.megabytes}
```

## Cron jobs

### `cron_jobs`

The rake tasks and job classes that admins can schedule. Anything not listed is rejected when a cron job is saved and never runs.

```ruby
config.cron_jobs.register_rake "reports:daily"
config.cron_jobs.register :retention, "RetentionJob"
```

See [Registering jobs](../features/cron-jobs.md#registering-jobs), and [Upgrading existing apps](../features/cron-jobs.md#upgrading-existing-apps) if your app already has cron jobs.

## Pagination

### `default_phone_country`

The country selected in phone fields, including the one on the sign-in page, until the user picks another. Use a lowercase ISO 3166-1 alpha-2 code:

```ruby
config.default_phone_country = "in"
```

A field can override it with `html_attrs: {data: {"initial-country": "gb"}}`. Catalyst doesn't look up the visitor's country from their IP address.

### `count_threshold`

Minimum row estimate required before index pages substitute an `EXPLAIN`-based planner estimate for the exact `COUNT(*)` query. On large tables this avoids a full count scan on every page load; estimated totals render with a `+` suffix (e.g. "50,000+ records found"). Estimates come from `fast_count`, which works on PostgreSQL; on other databases index pages always use the exact count. Defaults to `50_000`; set to `nil` to always use exact counts.

```ruby
config.count_threshold = 100_000
# or disable estimation entirely
config.count_threshold = nil
```

### `fast_count`

Catalyst adds `fast_count` to every ActiveRecord relation and model. It returns the PostgreSQL planner's row estimate from `EXPLAIN` without running the query, or `nil` when there is no estimate (for example on other databases). It ignores `count_threshold`, so apps can use it anywhere an approximate total is enough.

```ruby
Trip.fast_count                          # => 306_655 (estimate for the whole table)
Trip.where(status: "active").fast_count  # => 41_200 (estimate for the filtered rows)
```

## Deployment

To suppress Hatchbox deployment Slack notifications, set `DEPLOYMENT_ALERTS` to `false` in your Hatchbox environment variables — see [HatchboxScripts](../deployment/hatchbox-scripts.md#skipping-notifications).

## Related

- [CSS bundler](./css-bundler.md)
- [Translations](./translations.md)
- [Mobile App (Hotwire Native)](../features/mobile-app.md)
- [MCP server](../features/mcp-server.md)
- [Installation](../getting-started/installation.md)
