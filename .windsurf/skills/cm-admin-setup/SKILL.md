---
name: cm-admin-setup
description: Guides development of cm-admin Ruby DSL for creating admin panels with proper syntax and patterns
---

## Documentation Reference

Before making changes, always read the latest documentation at:
https://docs.cm-admin.commutatus.com/docs/DslMethods

## How to Use This Skill

1. Read the documentation URL above using @web
2. Follow the patterns in the supporting files in this folder
3. Use model-template.rb as a starting point for new admin models

## Getting Database Fields from Schema

Before creating a cm-admin file, check `db/schema.rb` to get all database fields for the model:

### Finding the Table Name

The table name in `schema.rb` is the **pluralized, snake_case** version of the model name:

| Model Name  | Table Name in schema.rb |
| ----------- | ----------------------- |
| `User`      | `users`                 |
| `BlogPost`  | `blog_posts`            |
| `OrderItem` | `order_items`           |
| `Person`    | `people`                |

### Steps

1. Open `db/schema.rb`
2. Search for `create_table "table_name"` (use pluralized model name)
3. Copy all field names and types listed within that table block
4. Add those fields to your cm-admin configuration
5. Fields not to be added on `cm_new` and `cm_edit`: `id`, `created_at`, `updated_at`

### Example

For a `Product` model, look for:

```ruby
create_table "products", force: :cascade do |t|
  t.string "name"
  t.integer "price_cents"
  t.text "description"
  t.datetime "created_at"
  # ... add these fields to cm-admin
end
```

## Quick Reference

1. Use @web to read https://docs.cm-admin.commutatus.com/docs/FieldTypes
2. See `app/models/concerns/cm_admin/constant.rb` for a complete working example.
