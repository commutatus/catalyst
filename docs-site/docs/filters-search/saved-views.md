---
title: Saved Views
sidebar_label: 🔖 Saved Views
description: Let each user save filters, sort, columns, page size and view type of an index page as a named view.
sidebar_position: 6
doc_type: feature
---

# Saved Views

Saved Views let each user save the current state of an index page under a name and return to it in one click. A view stores:

- Search and filters (standard and [advanced](./advanced-filters.md))
- Sort
- Visible and hidden columns, including column order (Manage Columns)
- Records per page
- View type (`table`, `card`, `kanban`)

Views are private to their owner (`Current.user`) and scoped per model. Association tabs keep their own set of views. Saved Views replace the old **Index Preference** feature (`ct_index_preferences`).

## Quick example

```bash
rails generate catalyst:ct_page_view
rails db:migrate
```

No DSL is needed: **Save View** appears on every index page and association tab.

## Setup

### 1. Run the generator

```bash
rails generate catalyst:ct_page_view
rails db:migrate
```

The migration:

- Enables the PostgreSQL `citext` extension, so view names are case-insensitive.
- **Drops the legacy `ct_index_preferences` table** if it exists. Its data is not migrated.
- Creates `ct_page_views`:

| Column                     | Type                    | Notes                                                |
| -------------------------- | ----------------------- | ---------------------------------------------------- |
| `owner`                    | polymorphic reference   | Required. Set to `Current.user`                      |
| `name`                     | `citext`                | Required                                             |
| `ar_model_name`            | `string`                | Model whose index page the view belongs to           |
| `associated_ar_model_name` | `string`, default `''`  | Parent model when the view is on an associated tab   |
| `visible_columns`          | `string[]`              | Ordered                                              |
| `hidden_columns`           | `string[]`              |                                                      |
| `is_default`               | `boolean`               | At most one per owner / model (partial unique index) |
| `view_type`                | `integer` enum          | `table: 0`, `card: 1`, `kanban: 2`                   |
| `records_per_page`         | `integer`, default `20` |                                                      |
| `filter_params`            | `jsonb`                 | Decoded filters hash                                 |
| `sort_params`              | `json`                  |                                                      |

See [Generators](../reference/generators.md#ct-page-view-generator).

### 2. Requirements

- `DEFAULT_PER_PAGE` must be defined (it is generated in `config/initializers/constants.rb`). `PER_PAGE_OPTIONS` is optional and defaults to `[10, 20, 50, 100]`.
- `Current.user` must be set for admin requests.
- PaperTrail must be set up. `Catalyst::PageView` uses `has_paper_trail`.

There is no DSL to add: Saved Views appear on every index page and associated table.

## Using saved views

| Action                | How                                                                                                       |
| --------------------- | --------------------------------------------------------------------------------------------------------- |
| Save a view           | Set filters, sort, and columns, then **Save View**, enter a name, and **Save**                            |
| Apply a view          | **Saved Views**, then click the view                                                                      |
| Update a view         | Apply it, then change filters, sort, columns, or page size. Changes are **auto-saved** to the active view |
| Clear the active view | Click **×** on the view button. This returns to the unfiltered page                                       |
| Set as default        | Use the **⋮** menu, then **Set as Default**. The view opens automatically when you visit the page         |
| Others                | Use the **⋮** menu: **Copy Link**, **Edit** (rename), **Duplicate**, **Delete**                           |

### Default view behaviour

When a user opens an index page with **no** `filters`, `current_ct_page_view_id`, `clear_filters`, or `clear_ct_page_view` params, they are redirected to their default view. Links that already carry any of these params, such as shared filtered links, open as-is.

### Shareable links

A view applies itself through query params: `current_ct_page_view_id`, `filters`, `sort`, and `view_type`. **Copy Link** copies these params. Because views belong to their owner, other users only get the filters, sort, and view type from the link, not your saved columns.

### Column names

A view stores columns by field name, so each column on a page needs its own. For two associations of the same class, give each column its own method, such as an alias:

```ruby
# app/models/location.rb
alias_method :from_location_name, :display_name
alias_method :to_location_name, :display_name
```

The `valid catalyst model definitions` spec and `bin/rails catalyst:verify` report columns that share a name. If their `display_if` never shows both to the same user, [accept the reported problem](../getting-started/testing.md) with `ignore:`.

## Routes

These routes are added automatically for every Catalyst model, with no setup needed:

| Verb   | Path                                    | Action                   |
| ------ | --------------------------------------- | ------------------------ |
| GET    | `/<models>/ct_page_views`               | `list_ct_page_view`      |
| POST   | `/<models>/ct_page_views`               | `create_ct_page_view`    |
| PUT    | `/<models>/ct_page_views/:id`           | `update_ct_page_view`    |
| DELETE | `/<models>/ct_page_views/:id`           | `destroy_ct_page_view`   |
| POST   | `/<models>/ct_page_views/:id/duplicate` | `duplicate_ct_page_view` |

Route helpers follow the pattern `<action>_ct_page_view_<model>_path`, for example `create_ct_page_view_user_path`. The list route's helper is `ct_page_view_<model>_path`.

## Recipes

```ruby
view = Catalyst::PageView.create!(
  owner: user,
  name: 'Active adults',
  ar_model_name: 'User',
  filter_params: { advanced: [{ filter_type: 'single_select', filter_name: 'status', condition: 'is', value: 'active' }] },
  sort_params: { created_at: { dir: 'desc', type: nil } },
  visible_columns: %w[name email status],
  records_per_page: 50,
  is_default: true
)

view.apply_params # => { current_ct_page_view_id: 1, filters: "eJy...", sort: { "created_at" => { ... } } }
view.apply_url    # => index path with the params above
```

Setting `is_default: true` automatically unsets the previous default for the same owner, model, and associated model.

## Upgrading from Index Preference

See the [v8.2.0 upgrade guide](../upgrading/v8.2.0.md#index-preferences-replaced-by-saved-page-views).

## Related

- [Filters](./filters.md) and [Sorting](./sorting.md)
- [v8.2.0 upgrade guide](../upgrading/v8.2.0.md)
