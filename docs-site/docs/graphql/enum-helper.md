---
title: Enum Helper
sidebar_label: 🔢 Enum Helper
description: Build GraphQL enum types from a model enum or an array of values.
sidebar_position: 3
---

# Enum Helper

`Types::EnumHelpers` builds GraphQL enum types without writing a class for each one. It ships with the `cm-graphql` companion library.

## Quick example

```ruby
field :listing_type, Types::EnumHelpers.enum_from_model(Listing, "listing_type"), null: true
```

## `enum_from_model`

Builds a GraphQL enum from a model's `enum` attribute — one `value` per enum key.

| Argument             | Description                                                       |
| -------------------- | ----------------------------------------------------------------- |
| model                | The ActiveRecord model.                                           |
| enum name            | The enum's name on the model, as a string.                        |
| `graphql_enum_name:` | Optional type name. Defaults to `<Model><TitleizedEnumName>Enum`. |

```ruby
field :listing_type, Types::EnumHelpers.enum_from_model(Listing, "listing_type"), null: true

# Override the generated type name
field :listing_type, Types::EnumHelpers.enum_from_model(Listing, "listing_type", graphql_enum_name: "MyCustomName"), null: true
```

## `enum_from_array`

Builds a GraphQL enum from an array of string values — useful for values that aren't backed by a model enum, such as sortable columns.

| Argument          | Description                           |
| ----------------- | ------------------------------------- |
| values            | Array of strings for the enum values. |
| graphql type name | The GraphQL type name.                |

```ruby
field :status, Types::EnumHelpers.enum_from_array(%w[draft published archived], "StatusEnum"), null: true
```

## Recipes

### Sort a list query by a fixed set of columns

```ruby
argument :column, Types::EnumHelpers.enum_from_array(%w[created_at name], 'CourseSortColumn'), required: false
argument :direction, Types::Enums::Base::SortDirection, required: false
```

## Related

- [List API](./list-api.md)
- [Paging type helper](./paging-type-helper.md)
