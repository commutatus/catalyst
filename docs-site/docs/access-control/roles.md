---
title: Roles & Permissions
sidebar_label: 🛡️ Roles & Permissions
description: Manage roles and per-action permissions with scopes.
sidebar_position: 2
---

# Roles & Permissions

Admins create roles (`Catalyst::Role`) and enable permissions per model and action from the **Roles** page. Every admin page, action, export, search and MCP tool checks these permissions, optionally limited to a permission scope. Each user gets one role, and a user without a role can't open anything.

## Quick example

```bash
rails g catalyst:install_role
rails g migration AddCtRoleToUser ct_role:references
rails db:migrate
```

```ruby
catalyst do
  policy_scopes [{ scope_name: "test_supplier_filter", display_name: "By Test Supplier" }]
end
```

## Setup

### 1. Add the role and permission tables

```bash
rails g catalyst:install_role
```

Requires the `paper_trail` gem.

### 2. Add the role column to users

```bash
rails g migration AddCtRoleToUser ct_role:references
```

The column name must be `ct_role_id`, or every permission check fails.

### 3. Add the unique index for bulk permission updates

```bash
rails g catalyst:add_unique_index_to_permissions
```

Adds a unique index on `(ar_model_name, action_name, ct_role_id)` so bulk permission updates can use `upsert_all`.

### 4. Assign roles to users

1. Add `request_params` as an attribute in `app/models/current.rb`.
2. Set it on every request so Catalyst can identify the action being checked:

```ruby title="app/controllers/concerns/authentication.rb"
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :check_current_user
    before_action :set_params
  end

  def set_params
    Current.request_params = params if params
  end
end
```

3. Add `belongs_to :ct_role, optional: true` to the User model.
4. Add `Catalyst::Role` to `config.included_models` in `config/initializers/catalyst.rb`.
5. Set `ct_role_id` on a user and log in as that user.

## Keep the Admin role up to date

A model you register later has no permissions yet, so even an Admin is denied access to it. `catalyst:install_role` adds this line to `db/seeds.rb`; add it yourself if your app was set up before that:

```ruby title="db/seeds.rb"
Catalyst::Role.grant_admin_access!
```

Run the seeds after registering a model in `config.included_models` or adding an action to one:

```bash
bin/rails db:seed
```

`grant_admin_access!` creates the **Admin** role if it doesn't exist and gives it every permission it is missing on the registered models, with **Full Access**. It never changes the scope of an existing permission, so it is safe to run repeatedly. `db:prepare` and `db:setup` run it too when they seed a new database.

:::warning
Running the seeds restores any permission someone removed from Admin. To limit what a user can do, give them another role, or narrow the permission's scope instead of removing it.
:::

## Permission scopes

Every permission gets a `Full Access` scope by default. Declare extra scopes on the model:

```ruby
catalyst do
  policy_scopes [{ scope_name: 'test_supplier_filter', display_name: 'By Test Supplier' }]
end
```

Only scopes declared here can be granted. Saving or importing a permission with any other scope name is rejected, and a stored scope that is no longer declared returns no records and is logged and [reported](../features/error-reporting.md). If you rename or remove a scope, update the roles that use it.

## Using permission scopes in code

`ct_permission_scoped_records` filters records by the current user's permission scope — useful in background jobs, custom controllers and helpers where you need the same scoping as the admin UI. It lives in `Catalyst::PermissionHelper`:

```ruby
module Catalyst
  module CustomHelper
    include Catalyst::Admin::PermissionHelper

    def select_options_for_users(_ = nil, _ = nil)
      ct_permission_scoped_records(::User).map { |user| [user.ct_display_name, user.id] }
    end
  end
end
```

```ruby
ct_permission_scoped_records(model_class)
```

- `model_class` — the ActiveRecord model class to scope (`User`, `Order`, …)
- Returns an `ActiveRecord::Relation` scoped to the user's permissions

It finds the user's permission for the model's `index` action, and calls the permission's scope on the model when it isn't `'all'`. A scope that isn't declared in `policy_scopes` returns no records. Requires the user to have a `ct_role` with `ct_permissions`; without an `index` permission it returns `model_class.all`.

## Checking permissions in code

Always check permissions, never role names. Add these helpers to your User model:

```ruby
def permission_with_scope?(model_name:, action_name:, scope_name:)
  ct_role.ct_permissions.where(ar_model_name: model_name, action_name:, scope_name:).exists?
end

def has_permission?(model_name, action_name)
  return false unless ct_role.present?

  ct_role.ct_permissions.exists?(ar_model_name: model_name, action_name: action_name)
end
```

With a scope:

```ruby
unless Current.user.permission_with_scope?(model_name: 'ReimbursementRequest', action_name: 'revert_acknowledged', scope_name: 'all')
  # handle unauthorized
end
```

Without a scope:

```ruby
column :note_type, header: 'Note Type', field_type: :enum, display_if: lambda { |_|
  ::Current.user.has_permission?('Customer', 'customer_restricted_fields')
}
```

`display_if` is enforced on the server as well as in the page:

- A hidden column is left out of exports and of MCP list and aggregate results. A show field or section hidden for a record is left out of MCP get. MCP tool schemas still name the field, as they are shared by all users.
- A custom action, edit or delete is refused for a record its `display_if` rejects, and so is an action whose `display_if` raises.

Avoid role checks like `Current.user&.role?('admin')` or `Current.user.ct_role.name == 'admin'` — they bypass the permission system.

## How permissions are checked

A user may run an action on a model only when their role has a permission for that action. The action must be one the model declares, so a permission left behind for a removed action grants nothing. Records are limited to the permission's scope from `policy_scopes`, or not limited when the scope is **Full Access**. Access checks raise `Catalyst::NotAuthorizedError`, which admin pages turn into the access-denied page.

## Sidekiq dashboard

Catalyst mounts the Sidekiq web UI (with Sidekiq-Cron's tab) at `/sidekiq` under the path you mount Catalyst at (for example `/catalyst/sidekiq`). Only signed-in users whose role has **Background jobs** switched on can open it. Signed-out visitors are redirected to sign in, and users without access are sent to the access-denied page.

Install the migration that adds the switch to roles, then turn it on from a role's edit page:

```bash
bin/rails catalyst:install_migrations
bin/rails db:migrate
```

The migration is required: until it runs, the roles pages and the dashboard raise an error.

To decide access yourself, define `can_access_sidekiq?` on your user model. When it is defined, Catalyst uses it instead of the role switch:

```ruby
class User < ApplicationRecord
  def can_access_sidekiq?
    email.end_with?("@example.com")
  end
end
```

A Sidekiq UI your app mounts itself, such as `mount Sidekiq::Web => "/sidekiq"` in `config/routes.rb`, is not protected by Catalyst. Remove it, along with `require "sidekiq/web"`.

## Recipes

### Show a field only with a scoped permission

```ruby
tab :details, '' do
  row do
    show_section 'Details' do
      field :status, field_type: :badge, badge_class: Item::STATUS_TAG_COLOR, display_if: ->(record) {
        scoped_model = Catalyst::ItemPolicyArchiveScope.new(Current.user, ::Item).resolve
        scoped_model.find_by(id: record.id).present?
      }
    end
  end
end
```

### Set a default redirect path for a role

Set the root route and add a `default_redirect_path` column on `ct_roles` (added automatically in new apps):

```ruby title="config/routes.rb"
root 'catalyst/static#index'
```

```ruby
add_column :ct_roles, :default_redirect_path, :string, default: "#{Catalyst::Engine.mount_path}/users"
```

## What a missing permission blocks

A role without a permission can't use that action from any route: pages, drawers, modals, collection actions and MCP tools all check it, and the action's policy scope returns no records.

A denied page request is redirected to the access-denied page. Denied JSON, XHR and Turbo requests get a 403 instead: JSON with a `message`, Turbo Streams with a toast.

- A dashboard table lists nothing unless the role has the **Index** permission on the table's model.
- A record's tabs and history need the **Show** permission on the record as well as their own.
- Posting a comment needs the **Comments** permission on the record's model, and the record must be inside the role's **Show** scope.

## Related

- [Authentication & OTP](./authentication-otp.md)
- [Has One Tab](../views/has-one-tab.md): policies for association tabs
- [Generators](../reference/generators.md#install-role-generator)
