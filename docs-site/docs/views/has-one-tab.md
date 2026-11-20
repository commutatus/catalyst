---
title: Has One Tab
sidebar_label: 🔗 Has One Tab
description: Show a has_one associated record as a profile view inside a show-page tab.
sidebar_position: 10
---

# Has One Tab

A tab with `relationship_type: :has_one` shows a single associated record as a profile view, with Edit, Delete and custom actions, instead of a paginated list. When no record exists yet, the tab shows an empty state with an **Add** button. When the user lacks permission, it shows a permission denied state.

## Quick example

```ruby
cm_show do
  tab :profile, "profile",
      associated_model: "profile",
      layout_type: "cm_association_show",
      relationship_type: :has_one,
      show_count: false
end
```

## Options

```ruby
tab(tab_name, action_name,
    associated_model: nil,
    layout_type: nil,
    relationship_type: :has_many,
    show_count: true,
    display_if: nil,
    allow_create_action: -> { true },
    eager_load_associations: nil,
    &block)
```

Pass `relationship_type: :has_one` alongside `layout_type: 'cm_association_show'` in the `tab` declaration. See [`tab`](./tabs.md) for every option.

| Name                      | Type               | Required | Default       | Description                                                           |
| ------------------------- | ------------------ | -------- | ------------- | --------------------------------------------------------------------- |
| `tab_name`                | `String \| Symbol` | Yes      | —             | Tab label shown in the navigation.                                    |
| `action_name`             | `String`           | Yes      | —             | Unique action name (used in routes and policy scopes).                |
| `associated_model`        | `String`           | Yes      | —             | The `has_one` association name on the parent model.                   |
| `layout_type`             | `String`           | Yes      | —             | Must be `'cm_association_show'` for has-one tabs.                     |
| `relationship_type`       | `Symbol`           | Yes      | `:has_many`   | Set to `:has_one` to enable single-record display.                    |
| `show_count`              | `Boolean`          | No       | `true`        | Set to `false` to hide the badge, or leave `true` to show 0/1.        |
| `display_if`              | `Proc`             | No       | `-> { true }` | Lambda returning a boolean to conditionally show the tab.             |
| `allow_create_action`     | `Proc`             | No       | `-> { true }` | Lambda controlling whether the Add button appears on the empty state. |
| `eager_load_associations` | `Array`            | No       | `nil`         | Associations to eager-load when fetching the record.                  |

## How it works

`relationship_type: :has_one` changes what the tab renders:

| State                                | What renders                                                      |
| ------------------------------------ | ----------------------------------------------------------------- |
| Record exists and user has access    | Profile view with fields, Edit/Delete/custom actions              |
| Record does not exist                | Empty state with an **Add** button that pre-fills the association |
| User lacks permission (Pundit scope) | Permission denied message                                         |

The tab badge shows **0** or **1** instead of a record count.

## Behaviour details

### Empty state

When no associated record exists, the tab renders an **Add** button. Clicking it opens the associated model's create form and pre-fills:

- `associated_id` — the parent record's ID
- `associated_class` — the parent model name
- `foreign_key` — the foreign key column
- `polymorphic_name` — set automatically for polymorphic associations

### Permission denied state

If a Pundit policy scope exists for the action and the record does not pass the scope check, the permission denied state is shown instead of the record. No record data is leaked.

### Actions bar

The profile view renders an actions bar above the record fields with:

- **Edit** button — links to the associated model's edit page with a `referrer` param so the user returns to the parent show page after saving.
- **Custom actions** dropdown — respects `display_type` (`:button`, `:modal`, `:form_modal`, `:link`).
- **Delete** button — opens the destroy modal; shown only when the user has permission.

## `has_many` vs `has_one` tab

| Behaviour               | `has_many` (default)          | `has_one`                        |
| ----------------------- | ----------------------------- | -------------------------------- |
| `layout_type`           | `cm_association_index`        | `cm_association_show`            |
| `relationship_type`     | `:has_many` (default)         | `:has_one`                       |
| Renders                 | Paginated table / card list   | Single record profile view       |
| No record state         | Empty table                   | Empty state with Add button      |
| Permission denied state | Standard Pundit scope on list | Dedicated permission denied view |
| Tab badge               | Record count                  | 0 or 1                           |
| `show_count`            | Usually `true`                | Usually `false`                  |

## Recipes

### Full setup

#### 1. Model Setup

```ruby
class User < ApplicationRecord
  has_one :profile
end

class Profile < ApplicationRecord
  belongs_to :user
end
```

#### 2. cm_admin Configuration

```ruby
# app/models/cm_user.rb
cm_admin do
  cm_show do
    tab :profile, 'profile',
        associated_model: 'profile',
        layout_type: 'cm_association_show',
        relationship_type: :has_one,
        show_count: false
  end
end

# app/models/cm_profile.rb
cm_admin do
  cm_show do
    cm_section 'Personal Details' do
      field :first_name
      field :last_name
      field :bio
    end
  end
end
```

#### 3. Permissions

Add the action to the Pundit policy and policy scope for the associated model. For example:

```ruby
# app/policies/cm_admin/profile_policy.rb
class CmAdmin::ProfilePolicy < CmAdmin::ApplicationPolicy
  class ProfileScope < Scope
    def resolve
      scope.where(user: user)
    end
  end

  def show? = true
  def edit? = true
  def destroy? = true
end
```

After adding the tab, update the permissions for the relevant roles in the **Permissions** tab inside cm_admin.

## Related

- [Tabs](./tabs.md)
- [Roles & Permissions](../access-control/roles.md)
