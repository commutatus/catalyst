---
title: Installation
sidebar_label: 📦 Installation
description: Add Catalyst to a Rails app, run the install generator and set up authentication and roles.
sidebar_position: 2
---

# Installation

Add Catalyst to an existing Rails app and mount it at `/admin`.

## Requirements

| Requirement | Version                                                                                                                           |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------- |
| Ruby        | 3.3 or later                                                                                                                      |
| Rails       | 8.0 or later                                                                                                                      |
| Node.js     | Needed at build time: `assets:precompile` compiles Catalyst's CSS with Dart Sass ([CSS bundler](../customization/css-bundler.md)) |
| PaperTrail  | Needed for roles and record history (`paper_trail` gem)                                                                           |

## 1. Add the gem

```ruby title="Gemfile"
source "https://gems.betterplatforms.dev" do
  gem "better-platforms-catalyst"
end

gem "paper_trail"
```

Keep the `source` block: Catalyst is published on the Better Platforms gem server, and an unrelated gem called `catalyst` is published on rubygems.org.

```bash
bundle install
```

## 2. Run the install generator

```bash
rails generate catalyst:install
```

This installs Action Text and `i18n-active_record`, mounts the engine at `/admin`, creates `config/initializers/catalyst.rb` and the `catalyst/custom.js` / `custom.css` assets, and runs the file import/export migrations. See the [Install generator](../reference/generators.md#install-generator) for the full list.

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

Assign the role to your user in `rails console`. If you don't have a user yet, start the server and sign up at `/users/sign_up` first:

```ruby
user = User.find_by!(email: "you@example.com")
user.update!(ct_role: Catalyst::Role.find_by(name: "Admin"))
```

See [Roles & Permissions](../access-control/roles.md).

## 5. Copy any remaining migrations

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

## Verify

Start the server and open `http://localhost:3000/admin`. Devise sends you to your app's root page after signing in, so open `/admin` again: you should see the first page your role can open, with the sidebar.

:::tip
Missing a model in the sidebar? Every model must be listed in `config.included_models` in `config/initializers/catalyst.rb`.
:::

## Next steps

- [Build your first admin page](./quickstart.md)
- [Configuration options](../customization/configuration.md)
