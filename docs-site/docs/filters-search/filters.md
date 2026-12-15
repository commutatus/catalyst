---
title: Filters
sidebar_label: ⚗️ Filters
description: Add search, select, date, range and string filters to index pages with filter.
sidebar_position: 1
---

# Filters

`filter` adds a filter to the filter bar of an [index page](../views/index-page.md) or a [dashboard](../features/dashboards.md).

## Quick example

```ruby
index do
  filter %i[name email], :search, placeholder: "Search"
  filter :status, :multi_select, helper_method: :select_options_for_status
  filter :user_id, :single_select, helper_method: :select_options_for_user
  filter :created_at, :date
  filter :age, :range
  filter :email, :string
end
```

## Options

```ruby
filter(db_column_name, filter_type = nil, options = {})
```

| Filter type      | Matches                                                                                          |
| ---------------- | ------------------------------------------------------------------------------------------------ |
| `:search`        | Text search across one or more columns. The only type that accepts an array of columns.          |
| `:single_select` | One option. Defaults to the model's enum values when the column is an enum.                      |
| `:multi_select`  | Any of the selected options. Used automatically when `filter_type` is omitted on an enum column. |
| `:date`          | A date range.                                                                                    |
| `:range`         | A numeric range.                                                                                 |
| `:string`        | A text value with operators (contains, is, …).                                                   |

| Name                      | Type           | Default                             | Description                                                                                                                           |
| ------------------------- | -------------- | ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `placeholder`             | `String`       | depends on type                     | Placeholder text.                                                                                                                     |
| `display_name`            | `String`       | Column name, titleized              | Label of the filter.                                                                                                                  |
| `helper_method`           | `Symbol`       | `nil`                               | Method in `Catalyst::CustomHelper`, called with no arguments, returning the select options. Use the built-in `:ct_boolean_filter_options` for Yes/No filters; enum columns get their options automatically. |
| `fetch_config`            | `Hash`, `Proc` | `nil`                               | Fetch select options remotely from a model scope as the user types. See [Remote options](../fields/select-options.md#remote-options). |
| `filter_with`             | `Symbol`       | `nil`                               | Model scope that applies the filter. See [Custom filter method](./custom-filter-method.md).                                           |
| `active_by_default`       | `Boolean`      | `nil`                               | Show the filter in the bar without the user adding it.                                                                                |
| `default_value`           | `Proc`         | `nil`                               | Lambda returning the value applied when the URL has no filter params.                                                                 |
| `allow_select_all_option` | `Boolean`      | `true`                              | Show a `(Select All)` option in `:multi_select` filters. UI only: the selected values are sent.                                       |
| `allow_empty_option`      | `Boolean`      | `true` (`false` with `filter_with`) | Show an `(Empty)` option in select filters.                                                                                           |
| `badge_class`             | `Hash`         | Column's `badge_class`              | Option value => `ct-badge-*` class, shows select options as coloured badges. See [Coloured options](#coloured-options).               |
| `display_if`              | `Proc`         | `->(_arg) { true }`                 | Lambda returning whether to show the filter.                                                                                          |

:::note
The `collection` option was removed. Passing it raises an `ArgumentError`. Return the options from a helper method instead, so models are not loaded when filters are defined.
:::

## Recipes

### Default filter values

```ruby
filter :status, :single_select, helper_method: :select_options_for_status, default_value: -> { "draft" }
filter :category, :multi_select, helper_method: :select_options_for_category, default_value: -> { ["A", "B"] }
filter :created_at, :date, default_value: -> { "#{30.days.ago.to_date} to #{Date.today}" }
filter :user_id, :single_select, helper_method: :user_collection, default_value: -> { Current.user.id }
```

### Options from a helper

```ruby
filter :user_id, :single_select, helper_method: :select_options_for_user
```

```ruby title="app/helpers/catalyst/custom_helper.rb"
def select_options_for_user
  User.order(:first_name).map { |user| [user.full_name, user.id] }
end
```

### Coloured options

Select filters show their options as the same badges as a `field_type: :badge` column. A filter on a column
with a `badge_class` uses that column's colours, whether the filter is declared before or after it:

```ruby
STATUS_TAG_COLOR = { draft: "ct-badge-blue", published: "ct-badge-green", archived: "ct-badge-gray" }.freeze

index do
  filter :status, :multi_select
  column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
end
```

Set `badge_class` on the filter when there is no such column, or to use other colours. Keys are the option values:

```ruby
filter :priority, :single_select, helper_method: :select_options_for_priority,
  badge_class: { low: "ct-badge-gray", medium: "ct-badge-yellow", high: "ct-badge-red" }
```

A helper method can also colour single options with a third element:

```ruby title="app/helpers/catalyst/custom_helper.rb"
def select_options_for_priority
  Priority.all.map { |priority| [priority.name, priority.id, { badge_class: priority.badge_class }] }
end
```

Valid classes are `ct-badge-blue`, `ct-badge-yellow`, `ct-badge-orange`, `ct-badge-purple`, `ct-badge-cyan`,
`ct-badge-green`, `ct-badge-gray` and `ct-badge-red`. Options fetched with `fetch_config` are not coloured.

### Remote options

`fetch_config` queries a scope on another model for the options, so large tables don't have to render every option up front:

```ruby
filter :user_id, :single_select, fetch_config: { model: "User", scope_name: "catalyst_search" }
```

```ruby title="app/models/user.rb"
scope :catalyst_search, ->(search:) {
  where("first_name ILIKE :q OR last_name ILIKE :q OR email ILIKE :q", q: "%#{search}%")
}
```

`dependent_fields` names other filters' `db_column_name`s; the scope gets one keyword per entry holding the other filter's current selection — a scalar for `:single_select`, an array for `:multi_select` — and when it changes this filter clears its selection and reloads the options:

```ruby
filter :state_id, :single_select, fetch_config: { model: "State", scope_name: "catalyst_search" }
filter :city_id, :single_select, fetch_config: { model: "City", scope_name: "catalyst_search",
                                                 dependent_fields: [:state_id] }
```

```ruby title="app/models/city.rb"
scope :catalyst_search, ->(search:, state_id: nil) {
  cities = where("name ILIKE ?", "%#{search}%")
  state_id.present? ? cities.where(state_id:) : cities.none
}
```

On filters the scope receives `search:` plus the dependent selections — no `object_class:`/`object_id:` (those are form-field only). Typed text is also applied through the fetch model's `index` `:search` filters; `override_search: true` leaves matching to the scope alone.

A lambda returns the config per user — it is called with `Current.user`:

```ruby
filter :user_id, :single_select,
  fetch_config: ->(user) { { model: "User", scope_name: user.admin? ? "catalyst_search" : "catalyst_search_team" } }
```

See [Remote options](../fields/select-options.md#remote-options) for all the config keys.

### Show filters without the user adding them

`active_by_default` pins the filter into the bar on first load:

```ruby
filter :status, :multi_select, active_by_default: true
filter :user_id, :multi_select, helper_method: :select_options_for_user,
  display_name: "Leave Applicant", active_by_default: true
```

### Ranges and dates

```ruby
filter :salary, :range                        # numeric min/max inputs
filter :start_date, :date                     # date range picker
filter :reason, :string, placeholder: "Search reason"
```

Date bounds cover whole days: the from date starts at `00:00` and the to date runs through `23:59`, so `filter :created_at, :date` with `2024-06-15 to 2024-06-16` includes records created at any time on the 16th. Bounds that already carry a time are used as given.

### Custom filter logic

```ruby
filter :status, :single_select, helper_method: :select_options_for_status, filter_with: :by_ticket_status
filter :currently_on_leave, :single_select, helper_method: :ct_boolean_filter_options,
  filter_with: :currently_on_leave
```

See [Custom filter method](./custom-filter-method.md) for the scope signature.

## Related

- [Advanced filters](./advanced-filters.md): nested AND/OR conditions with operators
- [Saved views](./saved-views.md): save filters per user
- [Global search](./global-search.md)
