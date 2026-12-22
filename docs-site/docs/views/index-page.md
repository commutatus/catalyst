---
title: Index Page
sidebar_label: 📋 Index Page
description: Configure the listing page with index - table, card or kanban views, columns, filters and sorting.
sidebar_position: 1
---

# Index Page

`index` configures the paginated listing of a model. It wraps every column, filter and sort option shown on that page.

## Quick example

```ruby
index do
  page_title "Posts"
  filter %i[title], :search, placeholder: "Search"
  sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

  column :title
  column :status, field_type: :badge, badge_class: { draft: "ct-badge-yellow", published: "ct-badge-green" }
  column :created_at, field_type: :date, format: "%d %b, %Y"
  column :updated_at, field_type: :date, format: "%d %b, %Y", header: "Last Updated At"
end
```

## Options

```ruby
index(display_name: nil, page_title: nil, page_description: nil, partial: nil, view_type: :table)
```

| Name               | Type     | Default                | Description                                                      |
| ------------------ | -------- | ---------------------- | ---------------------------------------------------------------- |
| `display_name`     | `String` | `nil`                  | Display name of the page.                                        |
| `page_title`       | `String` | Model name, pluralized | Page title.                                                      |
| `page_description` | `String` | `nil`                  | Text below the title. See [Page header](./index.md#page-header). |
| `partial`          | `String` | `nil`                  | Render this partial instead of the default page.                 |
| `view_type`        | `Symbol` | `:table`               | `:table`, `:card`, `:kanban` or `:calendar`.                    |

Inside the block you can use:

| Method                         | Description                                                  |
| ------------------------------ | ------------------------------------------------------------ |
| `column` / `all_db_columns`    | Columns of the listing. See [Columns](../fields/columns.md). |
| `filter`                       | Filters. See [Filters](../filters-search/filters.md).        |
| `sort`                         | Sort options. See [Sorting](../filters-search/sorting.md).   |
| `kanban_view`                  | Group a `:kanban` view by an enum column. See below.         |
| `calendar_view`                | Declare a `:calendar` view. See below.                       |
| `scope_list`                   | Model scopes always applied to this listing. See below.      |
| `eager_load_associations`      | Preload associations to avoid N+1 queries. See below.        |
| `custom_action`, `bulk_action` | Actions on the listing. See [Actions](/docs/actions).        |

## View types

| View type | Use it for                                                                         |
| --------- | ---------------------------------------------------------------------------------- |
| `:table`  | Default table layout with pagination.                                              |
| `:card`   | Media-rich models. Mark columns with `card_title`, `card_image` and `card_footer`. |
| `:kanban` | A board grouped by an enum column, such as a status. Needs `kanban_view`.          |
| `:calendar` | A month calendar, one record per day. Needs `calendar_view`.                   |

## Recipes

### Kanban board

```ruby
index view_type: :kanban do
  kanban_view "status"            # kanban_view(column_name, exclude: [], only: [])
  column :name, card_title: true
  column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
end
```

The column must be a Rails `enum` on the model: each enum key becomes a board column. Any other column, such as a plain string, raises an `ArgumentError` when the app boots. Pass enum keys (as strings) to `only:` to keep just those columns, or to `exclude:` to drop some (`only:` wins when both are set).

Each board column loads 20 cards at a time, or the `per_page` in the URL up to a maximum of 100, and loads more as you scroll. A `PER_PAGE_OPTIONS` value above 100 still loads 100 cards at a time on a board.

### Calendar view

```ruby
index view_type: :calendar do
  calendar_view date_field: :start_date, color_by: :status
  column :user_full_name, card_title: true
  column :status, badge_class: STATUS_TAG_CLASS
end
```

`calendar_view` is keyword-only; `date_field:` is required and names the date the record starts on. The chip's colours come from the `color_by` column's `badge_class`, and the chip is labelled by the `card_title` column — the same flag the card and kanban views use; without one, the chip shows the record id. For a record that spans several days, add `end_field: :end_date` and it renders as a bar stretching across its days; without it, the chip shows only on the start date.

### Card view

```ruby
index view_type: :card do
  column :cover, field_type: :image, card_image: true
  column :title, card_title: true
  column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
  column :created_at, field_type: :date, card_footer: true
end
```

When no column sets `card_title`, the first column is used.

### Always apply model scopes

`scope_list` chains the given model scopes onto this listing (and its record counts). To scope every action of a model, use `default_scopes` in the `catalyst` block instead.

```ruby
index do
  scope_list %i[active not_archived]
end
```

### Avoid N+1 queries

```ruby
index do
  eager_load_associations %i[author category]
  column :author_name
end
```

Catalyst registers these through [`ar_lazy_preload`](https://github.com/DmitryTsepelev/ar_lazy_preload) instead of `includes`: each association is loaded for every returned record in one query the first time it is accessed. To skip declaring them at all, enable auto-preload in the host app. Every accessed association is then preloaded for the whole relation, at the cost of sometimes preloading an association only one record needs.

```ruby title="config/initializers/ar_lazy_preload.rb"
ArLazyPreload.config.auto_preload = true
```

## Related

- [Show page](./show-page.md)
- [Saved views](../filters-search/saved-views.md): let users save filters, sort and columns
- [Importer](../actions/importer.md): CSV import from the listing
