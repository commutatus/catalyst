---
title: Installation
sidebar_label: 📦 Installation
description: Add Catalyst to a Rails app, run the install generator and set up authentication and roles.
sidebar_position: 2
---

# Installation

Add Catalyst to an existing Rails app and mount it at `/catalyst`.

:::tip
One command does all of this for a new app, or for an app with no sign-in or with Devise: see [Quickstart](./quickstart.md). Follow the steps below for any other setup.
:::

## Requirements

| Requirement | Version                                                                                                                           |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------- |
| Ruby        | 4.0 or later                                                                                                                      |
| Rails       | 8.1 or later                                                                                                                      |
| Node.js     | Needed at build time: `assets:precompile` compiles Catalyst's CSS with Dart Sass ([CSS bundler](../customization/css-bundler.md)) |
| Assets      | Propshaft, installed with Catalyst. Sprockets isn't supported ([moving from Sprockets](../customization/css-bundler.md#2-remove-sprockets)) |
| PaperTrail  | Needed for roles and record history (`paper_trail` gem)                                                                           |

## 1. Add the gem

```ruby title="Gemfile"
gem "better-platforms-catalyst"
gem "paper_trail"
```

```bash
bundle install
```

## 2. Run the install generator

```bash
rails generate catalyst:install
```

This installs Action Text and `i18n-active_record`, mounts the engine at `/catalyst`, creates `config/initializers/catalyst.rb` and the `catalyst/custom.js` / `custom.css` assets, and runs the file import/export migrations. See the [Install generator](../reference/generators.md#install-generator) for the full list.

### Use a different path

To serve the admin somewhere else, change the mount line the generator added:

```ruby title="config/routes.rb"
mount Catalyst::Engine => "/admin"
```

Catalyst reads the path from this line, so its links and redirects follow. If your app is already in use, also update paths saved outside the code: each role's default redirect path, `mount_path` in `config/catalyst_mobile.yml` if you set it, and the server URL in MCP clients.

## 3. Set up authentication

Catalyst reads the signed-in user from `Current.user`, and every admin page requires signing in. It calls [`config.authenticate_with`](../customization/configuration.md#authenticate_with) (`:authenticate_user!` by default) and raises `Catalyst::AuthenticationNotConfiguredError` if that method doesn't exist.

- **No authentication yet?** Run `rails generate catalyst:add_authentication`. It sets up Devise, an `Authentication` concern and the `Current` model.
- **OTP login?** Use the built-in flow: see [Authentication & OTP](../access-control/authentication-otp.md).
- **Existing auth?** Set `Current.user` in a `before_action` of your admin controllers, and set `config.authenticate_with` if your sign-in check isn't `authenticate_user!`.

## 4. Set up roles and permissions

Register `Catalyst::Role` first, so the **Admin** role can manage roles:

```ruby title="config/initializers/catalyst.rb"
config.included_models = [Catalyst::FileImport, Catalyst::FileExport, Catalyst::Role]
```

```ruby title="app/models/user.rb"
belongs_to :ct_role, class_name: "Catalyst::Role", optional: true
```

```bash
rails generate catalyst:install_role
rails generate migration AddCtRoleToUser ct_role:references
```

This creates the role and permission tables, PaperTrail's `versions` table if you don't have one, and an **Admin** role with every permission on the registered models.

Remove `null: false` from the generated `add_ct_role_to_user` migration, otherwise it fails when you already have users and new users can't sign up. Then run it:

```bash
rails db:migrate
```

See [Roles & Permissions](../access-control/roles.md).

## 5. Copy any remaining migrations

Do this before you start the server or open a console: the app can't boot until Catalyst's tables exist.

```bash
rails catalyst:install_migrations
rails db:migrate
```

Run both commands again until the first one prints `No pending Catalyst migrations`: some migrations add columns to tables created by the first run.

## 6. Build the stylesheets

```bash
rails catalyst:scss:build
```

This compiles Catalyst's CSS into `app/assets/builds`. In production, `assets:precompile` does it for you. See [CSS bundler](../customization/css-bundler.md).

## 7. Give yourself the Admin role

If you don't have a user yet, start the server and sign up at `/users/sign_up` first. Then assign the role in `rails console`:

```ruby
user = User.find_by!(email: "you@example.com")
user.update!(ct_role: Catalyst::Role.find_by(name: "Admin"))
```

## Verify

Start the server and open `http://localhost:3000/catalyst`. Devise sends you to your app's root page after signing in, so open `/catalyst` again: you should see the first page your role can open, with the sidebar.

:::tip
Missing a model in the sidebar? Every model must be listed in `config.included_models` in `config/initializers/catalyst.rb`.
:::

## Next steps

- [Build your first admin page](./quickstart.md)
- [Configuration options](../customization/configuration.md)
