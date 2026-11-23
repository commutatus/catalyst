---
title: Installation
sidebar_label: 📦 Installation
description: Add cm-admin to a Rails app, run the install generator and set up authentication and roles.
sidebar_position: 2
---

# Installation

Add cm-admin to an existing Rails app and mount it at `/admin`.

## Requirements

| Requirement | Version                                                                 |
| ----------- | ----------------------------------------------------------------------- |
| Ruby        | 3.3 or later                                                            |
| Rails       | 8.0 or later                                                            |
| Node.js     | Needed at build time: `assets:precompile` compiles cm-admin's CSS with Dart Sass ([CSS bundler](../customization/css-bundler.md)) |
| PaperTrail  | Needed for roles and record history (`paper_trail` gem)                 |

## 1. Add the gem

```ruby title="Gemfile"
gem "cm-admin"
```

```bash
bundle install
```

## 2. Run the install generator

```bash
rails generate cm_admin:install
```

This installs Action Text and `i18n-active_record`, mounts the engine at `/admin`, creates `config/initializers/cm_admin.rb`, `app/policies/application_policy.rb` and the `catalyst/custom.js` / `custom.css` assets (apps set up earlier keep them in `cm_admin/`, which still works), and runs the file import/export migrations. See the [Install generator](../reference/generators.md#install-generator) for the full list.

## 3. Set up authentication

cm-admin reads the signed-in user from `Current.user`.

- **No authentication yet?** Run `rails generate cm_admin:add_authentication`. It sets up Devise, an `Authentication` concern and the `Current` model.
- **OTP login?** Use the built-in flow: see [Authentication & OTP](../access-control/authentication-otp.md).
- **Existing auth?** Set `Current.user` in a `before_action` of your admin controllers.

## 4. Set up roles and permissions

```bash
rails generate cm_admin:install_role
rails generate migration AddCmRoleToUser cm_role:references
rails db:migrate
```

This creates `CmRole` and `CmPermission` and an **Admin** role with every permission. Assign a role to your user (`user.update!(cm_role: CmRole.find_by(name: "Admin"))`). See [Roles & Permissions](../access-control/roles.md).

## 5. Copy any remaining migrations

```bash
rails cm_admin:install_migrations
rails db:migrate
```

## Verify

Start the server and open `http://localhost:3000/admin`. After signing in you should see the cm-admin dashboard.

:::tip
Missing a model in the sidebar? Every model must be listed in `config.included_models` in `config/initializers/cm_admin.rb`.
:::

## Next steps

- [Build your first admin page](./quickstart.md)
- [Configuration options](../customization/configuration.md)
