# Role and Permission Management 🎭

## Overview

Role and permission management is facilitated through CmAdmin, which dynamically creates Pundit policies. This tool allows us to manage permissions via an intuitive interface.

## Features

- **Create Role:** Easily create any role needed for the application.
- **Manage Permissions:** View and modify all possible actions for each role, enabling or disabling permissions as necessary.

## Usage

### Adding Role and Permission Table

Run the following command to add the role and permission table:

```bash
rails g cm_admin:install_role
```

This Rake task generates a default migration.

**Note:** Ensure that you have the `paper_trail` gem installed before running the command.

### Creating Role Column on User Table

To create a role column in the user table, execute:

```bash
rails g migration AddCmRoleToUser cm_role:references
```

### Adding Unique Index for Bulk Permission Updates

For improved performance with bulk permission updates, add a unique composite index:

```bash
rails g cm_admin:add_unique_index_to_permissions
```

This creates a migration that adds a unique index on `(ar_model_name, action_name, cm_role_id)` to enable efficient `upsert_all` operations for permission management.

**Note:** The column name must be `cm_role_id`, or the policy will fail.

### Assigning Roles to Users

Currently, each user can be assigned only one role. To set the current request parameters:

1. In `app/models/current.rb`, add `request_params` as an attribute.
2. In `app/controllers/concerns/authentication.rb`, set the request parameters to help CmAdmin identify the action in the Pundit policy.

```ruby
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :check_current_user
    before_action :set_params
  end

  def set_params
    Current.request_params = params if params
  end

  # Add other methods here

end
```

3. Add `belongs_to :cm_role, optional: true` in the `User` model.
4. Include `CmRole` in the `config.included_models` section of `config/initializers/cm_admin.rb`.
5. Assign `cm_role_id` to `1` for any user in the `User` Model, and use that user to log in.

## Setting up scopes

By default, `Full Access` scopes is added to each permission item. To add additional scopes, use the following syntax:

```ruby
...
cm_admin do
  actions only: []
  icon_name "fa fa-user"
  policy_scopes [{ scope_name: 'test_supplier_filter', display_name: 'By Test Supplier' }]
  cm_index do
    page_title 'User'
  end
end
```

Scope names must be ActiveRecord scope methods on the model, written in
`snake_case` (for example `published` or `only_current_user`). cm-admin checks
the name against the model's declared `policy_scopes` both when a permission is
saved and when it is resolved. Unknown, malformed, and destructive scopes
(`delete_all`, `destroy_all`, `update_all`, `insert_all`, `upsert_all`, and
similar bulk methods) are rejected. A permission that resolves to an invalid
scope returns no records instead of every record.

## Using Permission Scopes in Code

The `cm_permission_scoped_records` helper method allows you to filter records based on the current user's permission scope for a given model. This is useful when you need to apply the same scoping logic outside of the standard CmAdmin interfaces (e.g., in background jobs, custom controllers, or models).

### Including the Helper

The helper is available in `CmAdmin::PermissionHelper`. Include it in your class or module:

```ruby
module CmAdmin
  module CustomHelper
    include CmAdmin::PermissionHelper

    def select_options_for_users(_ = nil, _ = nil)
      cm_permission_scoped_records(::User).map { |user| [user.cm_display_name, user.id] }
    end
  end
end
```

### Method Signature

```ruby
cm_permission_scoped_records(model_class)
```

- **model_class**: The ActiveRecord model class to scope (e.g., `User`, `Order`, `Item`)
- **Returns**: An `ActiveRecord::Relation` scoped according to the user's permissions

### How It Works

1. Looks up the current user's role and permissions
2. Finds the permission for the given model with action `'index'`
3. If the permission has a scope name (other than `'all'`), calls that scope on the model
4. Returns `model_class.none` when the scope is missing, unknown, malformed, or an ActiveRecord bulk method (fail-closed)

### Requirements

- User must have a `cm_role` association
- Role must have `cm_permissions` with the appropriate model and `'index'` action
- The model must define the scope method specified in the permission

## Permission Cache Invalidation

cm-admin loads a role's permissions once per request into `CmAdmin::PermissionSet`
and caches them under a key that includes the role id, its
`permissions_version`, and `updated_at`. Normal ActiveRecord writes also
invalidate the cache, but direct SQL writes (`update_all`, `upsert_all`, raw
`UPDATE`/`DELETE`, console sessions, other services) do not run callbacks.

To make those writes invalidate the cache too, add the permission versioning
migration:

```bash
rails generate cm_admin:add_cm_permission_versioning
rails db:migrate
```

The migration:

- adds `cm_roles.permissions_version`
- creates `AFTER INSERT/UPDATE/DELETE` row triggers on `cm_permissions` with
  [pg_trunk](https://github.com/nepalez/pg_trunk)
- creates an `AFTER TRUNCATE` statement trigger, because truncate does not fire
  row-level triggers
- backfills blank `scope_name` values to `all`, which is what they meant before
  scopes were validated

Existing apps that skip this migration keep working because the cache key falls
back to `cm_roles.updated_at`, but direct SQL writes will not invalidate the
cache until the migration is applied.

Because `pg_trunk` records objects in its own `pg_trunk` table, `db/schema.rb`
now contains `create_function` / `create_trigger` calls. cm-admin ships a small
compatibility layer for Rails 8.1, which moved `schema_migrations` creation to
instance methods.

## Overriding Policies

By default, roles and policies are enabled for all models in the application. To override a policy, use the following syntax:

```ruby
...
cm_admin do
  actions only: []
  icon_name "fa fa-user"
  override_policy true
  cm_index do
    page_title 'User'
  end
end
```

Then, create a policy file for the respective model, e.g., `app/policies/cm_admin/user_policy.rb`:

```ruby
class CmAdmin::UserPolicy < ApplicationPolicy
  def index?
    true
  end
  # Add other actions here
end
```

This structure helps ensure that your application's role and permission management is both flexible and secure.

## Permission based fields

We can apply permission logic to display a field on the interface. You can do this with the following syntax.

```ruby
...
tab :details, '' do
  row do
    cm_show_section 'Details' do
      field :status, field_type: :badge, badge_class: Item::STATUS_TAG_COLOR, display_if: -> (record) {
        scoped_model = CmAdmin::ItemPolicyArchiveScope.new(Current.user, ::Item).resolve
        return scoped_model.find_by(id: record.id).present?
      }
    end
  end
end

```

## Adding Default Redirect Path for a Role

- We can add default redirect path for a role via cm admin.
- need to add this on `routes.rb`.

```ruby
...
  root 'cm_admin/static#index'
```

- Create a migration to add a column for default redirect path. (Will be automatically added in new apps)

```ruby
...
  add_column :cm_roles, :default_redirect_path, :string, default: "#{CmAdmin::Engine.mount_path}/users"
```

## Permission-Based Access Control

Always use permission-based methods instead of role checks when controlling access to features, fields, or actions.

### Add these methods to your User model

First, add the following permission helper methods to your User model:

```ruby
def permission_with_scope?(model_name:, action_name:, scope_name:)
  permissions = ::CmCurrent.user_permissions
  return cm_role.cm_permissions.where(ar_model_name: model_name, action_name:, scope_name:).exists? if permissions.nil?

  permissions.find_by(ar_model_name: model_name, action_name:, scope_name:).present?
end

def has_permission?(model_name, action_name)
  return false unless cm_role.present?

  permissions = ::CmCurrent.user_permissions
  return cm_role.cm_permissions.exists?(ar_model_name: model_name, action_name: action_name) if permissions.nil?

  permissions.find_by(ar_model_name: model_name, action_name:).present?
end
```

`CmCurrent.user_permissions` is an in-memory index populated once per request by cm-admin, so these checks stay query-free during sidebar, table, and action rendering. The database fallback keeps the methods usable in jobs or other contexts where cm-admin has not loaded the current user's permissions.

### Use `permission_with_scope?` for scoped permissions

When checking permissions with a specific scope (e.g., 'all', 'own', 'team'):

```ruby
unless Current.user.permission_with_scope?(model_name: 'ReimbursementRequest', action_name: 'revert_acknowledged', scope_name: 'all')
  # Handle unauthorized access
end
```

### Use `has_permission?` for general permissions

When checking permissions without a scope:

```ruby
column :note_type, header: 'Note Type', field_type: :enum, display_if: lambda { |_|
  ::Current.user.has_permission?('Customer', 'customer_restricted_fields')
}
```

### Never use role checks

Avoid using role-based checks like:

- `Current.user&.role?('admin')`
- `Current.user.cm_role.name == 'admin'`

Instead, always use the permission methods defined above which provide fine-grained access control based on the user's role permissions.
