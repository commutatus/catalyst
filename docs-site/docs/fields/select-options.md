---
title: Select Options
sidebar_label: 🔽 Select Options
description: Fill single and multi select fields from an enum, a helper, or a model scope queried as the user types.
sidebar_position: 4
---

# Select Options

`:single_select` and `:multi_select` form fields get their options in one of three ways: the model's enum, a `helper_method`, or `fetch_config` — a model scope queried as the user types, for lists too large to render up front.

## Quick example

```ruby
section "Mode Of Transport" do
  form_field :status, input_type: :single_select, helper_method: :status_options
  form_field :transport_type_id, input_type: :single_select, helper_method: :transport_type_options
  form_field :route_id, input_type: :single_select,
             fetch_config: { model: "Route", scope_name: "catalyst_search" }
end
```

```ruby title="app/helpers/catalyst/custom_helper.rb"
def status_options(_record, _field_name)
  [["Vehicle", "vehicle"], ["Bike", "bike"]]
end

def transport_type_options(_record, _field_name)
  Constant.where(type: "transport_type").map { |item| [item.full_name, item.id] }
end
```

## Options

The first match wins:

| Source        | Option                 | Format                                                                                                 |
| ------------- | ---------------------- | ------------------------------------------------------------------------------------------------------ |
| Remote scope  | `fetch_config: {...}`  | Options fetched remotely as the user types. See [Remote options](#remote-options).                     |
| Helper method | `helper_method: :name` | Method in `Catalyst::CustomHelper` or `Catalyst::FilterOptionsHelper` called with `(record, field_name)`; returns `[[label, value], ...]`. |
| Enum          | none                   | Used automatically when the field is an enum: `[[key.titleize, key], ...]`.                            |

Labels are escaped. For markup in a label, return HTML built with `content_tag` or `safe_join`.

:::note
The `collection` option was removed. Passing it raises an `ArgumentError`. Return the options from a helper method instead — helpers are called at render time with the record, so static lists keep working and per-record options stay possible.
:::

## Helper methods

A `helper_method` you write must be a public method of `Catalyst::CustomHelper` (in `app/helpers/catalyst/custom_helper.rb`), or of a named module it includes. Catalyst's own `Catalyst::FilterOptionsHelper` methods work too.

When a select's options depend on another field, the browser asks `GET /requests/options` to call the helper again, passing `(parent_field, parent_value)`. The MCP `fetch_options` tool calls helpers the same way. Both only call a helper when:

- it meets the rule above,
- it is declared as `helper_method:` on a field or filter of some model (a name set only through `html_attrs` doesn't count), and
- the user's `ct_role` has at least one permission on a model that declares it.

Any other name — a method on `ApplicationHelper`, a private controller method, a Ruby or Rails built-in, or a helper only used by models the user can't open — returns an empty list and logs `Helper method not allowed`.

Option helpers that Catalyst defines in its other modules, such as `available_locales` or `select_options_for_ct_user_groups`, fill a select when the page renders but can't be called this way. To use one for a dependent select or through `fetch_options`, define your own method in `Catalyst::CustomHelper` that returns the same options.

:::warning Upgrading
Earlier versions also called methods found elsewhere on the view or controller, and any public helper whether or not a field declared it. Move any such options helper into `Catalyst::CustomHelper`, and declare it with `helper_method:` on the field or filter that uses it.
:::

## Remote options

`fetch_config` loads options remotely, keeping the list out of the page. The select queries Catalyst's `fetch_options` endpoint with what the user typed and loads results in pages of 10. The config travels as a signed payload, so only the declared model, scope and methods are reachable.

`fetch_config` works the same way on `:single_select` and `:multi_select` [filters](../filters-search/filters.md).

### Just a model name

`model:` is the only required key — `scope_name` defaults to `"all"`, so this offers every `User`:

```ruby
form_field :user_id, input_type: :single_select, fetch_config: { model: "User" }
```

Typing narrows the list through `User`'s `index` `:search` filters (see [How search is applied](#how-search-is-applied)) — if the model has none, every option shows regardless of what is typed. The model must define `ct_display_name` for the option labels — or set `title_method`.

### Config keys

| Key                | Type      | Default            | Description                                                               |
| ------------------ | --------- | ------------------ | ------------------------------------------------------------------------- |
| `model`            | `String`  | required           | Model that provides the options.                                          |
| `scope_name`       | `Symbol`  | `"all"`            | Scope called on the model.                                                |
| `dependent_fields` | `Array`   | `[]`               | Other fields or filters whose current values are passed to the scope.     |
| `title_method`     | `Symbol`  | `:ct_display_name` | Method called on each record for the option label.                        |
| `value_method`     | `Symbol`  | `:id`              | Method called on each record for the option value.                        |
| `override_search`  | `Boolean` | `false`            | Skip the model's index `:search` filters and let the scope own searching. |

### What the scope receives

The scope is called as `Model.<scope_name>(**args)` with these keywords:

| Keyword             | On forms | On filters | Value                                                                                                           |
| ------------------- | -------- | ---------- | --------------------------------------------------------------------------------------------------------------- |
| `search:`           | yes      | yes        | What the user typed — `""` on first open.                                                                       |
| `<dependent name>:` | yes      | yes        | One keyword per `dependent_fields` entry: the other control's current value. Always sent, `nil` when empty.     |
| `object_class:`     | yes      | —          | Class name of the record the form edits (`"Student"`, or the nested record's class inside `nested_form_field`). |
| `object_id:`        | yes      | —          | The record's id. Only sent when the record is persisted — give it a `nil` default so `new` forms work too.   |

- A dependent value arrives as a scalar for one selection or an array for a `:multi_select` — use `Array()` to normalize.
- Declare every keyword the config can send (`->(search:, brand_id: nil, object_class: nil, object_id: nil)`) or catch all of them (`->(**args)`). A scope that rejects any keyword is called with **no arguments** — it still works, but loses `search:` too. A scope taking one positional argument receives the whole hash.
- `object_class:`/`object_id:` let a scope load the record being edited and tailor options to it — see [Scope options to the record being edited](#scope-options-to-the-record-being-edited).

```ruby title="app/models/user.rb"
scope :catalyst_search, ->(search:, ct_role_id: nil, object_class: nil, object_id: nil) {
  records = where("first_name ILIKE :q OR last_name ILIKE :q OR email ILIKE :q", q: "%#{search}%")
  records = records.where(ct_role_id:) if ct_role_id.present?
  records
}
```

### Dependent fields

`dependent_fields` wires one control to another: when the named control's value changes, this select clears its selection and re-queries the scope with the new value.

- On a `form_field` it names sibling `form_field`s of the same object.
- On a `filter` it names other filters' `db_column_name`s — see [Remote options](../filters-search/filters.md#remote-options).
- Inside `nested_form_field`, prefix a name with `parent.` to read a field from the parent form. The scope receives it with dots flattened to underscores (`parent.vendor_id` → `parent_vendor_id:`).

### How search is applied

Typed text reaches the records in two places:

1. The scope gets it in `search:` — handle it there or ignore it.
2. The results are then narrowed through the fetch model's `index` `:search` filters — the same columns its index search uses. A scope that ignores `search:` (`-> { order(:name) }`) still becomes searchable when the model has a `:search` filter.

Set `override_search: true` to skip step 2 — the scope alone decides what matches. See [Own the search in the scope](#own-the-search-in-the-scope).

Labels for already-selected values are looked up with `value_method` when it names a database column (`Model.where(value_method => ids)`); when it doesn't, `helper_method` supplies them.

## Recipes

### Refill options when another field changes

```ruby
section "Vehicle" do
  form_field :brand_id, input_type: :single_select, fetch_config: { model: "Brand" }
  form_field :product_id, input_type: :single_select,
             fetch_config: { model: "Product", scope_name: "catalyst_search",
                             dependent_fields: [:brand_id] }
end
```

```ruby title="app/models/product.rb"
scope :catalyst_search, ->(search:, brand_id: nil) {
  products = where("name ILIKE ?", "%#{search}%")
  brand_id.present? ? products.where(brand_id:) : products.none
}
```

Changing the brand clears the product selection and reloads the list — `products.none` keeps it empty until a brand is picked.

### Depend on a parent field inside `nested_form_field`

Inside a nested form, `dependent_fields` resolves against the nested row — prefix with `parent.` to read a field of the record the form edits. Here each order line's products are limited to the order's chosen vendor:

```ruby
section "Order" do
  form_field :vendor_id, input_type: :single_select, fetch_config: { model: "Vendor" }
  nested_form_field :line_items do
    form_field :product_id, input_type: :single_select,
               fetch_config: { model: "Product", scope_name: "catalyst_search",
                               dependent_fields: ["parent.vendor_id"] }
    form_field :quantity
  end
end
```

```ruby title="app/models/product.rb"
scope :catalyst_search, ->(search:, parent_vendor_id: nil) {
  products = where("name ILIKE ?", "%#{search}%")
  parent_vendor_id.present? ? products.where(vendor_id: parent_vendor_id) : products
}
```

### Own the search in the scope

`override_search: true` skips the index `:search` filters so the scope alone decides what the typed text matches — for example when it searches an associated table:

```ruby
form_field :assignee_id, input_type: :single_select,
  fetch_config: { model: "User", scope_name: "catalyst_search_assignable", override_search: true }
```

```ruby title="app/models/user.rb"
scope :catalyst_search_assignable, ->(search:) {
  joins(:profile).where(active: true)
                 .where("profiles.display_name ILIKE :q OR users.email ILIKE :q", q: "%#{search}%")
}
```

### Scope options to the record being edited

On forms the scope also receives `object_class:` and `object_id:` — the class and id of the record the form edits (`object_id` is absent on `new`). Load the record to tailor options — here a shipment's hubs are limited to its own region:

```ruby
form_field :hub_id, input_type: :single_select,
             fetch_config: { model: "Hub", scope_name: "catalyst_search" }
```

```ruby title="app/models/hub.rb"
scope :catalyst_search, ->(search:, object_class: nil, object_id: nil) {
  hubs = where("name ILIKE ?", "%#{search}%")
  if object_class == "Shipment" && object_id.present?
    hubs = hubs.where(region_id: ::Shipment.find(object_id).region_id)
  end
  hubs
}
```

### Custom labels and values

`title_method` and `value_method` pick what shows in the option and what is submitted:

```ruby
form_field :country_id, input_type: :single_select,
  fetch_config: { model: "Country", scope_name: "catalyst_search",
                  title_method: :name_with_flag }
```

```ruby title="app/models/country.rb"
def name_with_flag = "#{flag_emoji} #{name}"
```

Keep `value_method` on a database column (like the default `:id`) — selected values are re-fetched with `Model.where(value_method => ids)` to render their labels. With a non-column method, existing selections can't resolve their label; add `helper_method` as the fallback.

### Different options per record

Pass a lambda instead of a hash — it receives the form's record and returns the config (or `nil` to fall back to `helper_method`):

```ruby
form_field :category_id, input_type: :single_select,
  fetch_config: ->(record) { { model: "Category", scope_name: record.published? ? "published_categories" : "catalyst_search" } }
```

## Related

- [Form fields](./form-fields.md)
- [Filters](../filters-search/filters.md)
- [Custom actions](../actions/custom-actions.md)
