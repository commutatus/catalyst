---
title: Rich Text Templates
sidebar_label: ✍️ Rich Text Templates
description: Reusable rich text templates, inserted with a / slash command in any Lexxy rich text field.
sidebar_position: 9
doc_type: feature
---

# Rich Text Templates

Admins save reusable rich text templates (`Catalyst::Prompt`), grouped by category, and insert them into any rich text field by typing `/`.

## Quick example

```bash
rails generate catalyst:add_prompts_with_constants
rails db:migrate
```

Add `Catalyst::Prompt` to `config.included_models`, create a template under **CT Prompts**, then type `/` in any rich text field:

```ruby
form_field :body, input_type: :rich_text
```

## Setup

### 1. Run the generator and migrate

```bash
rails generate catalyst:add_prompts_with_constants
rails db:migrate
```

Creates two migrations: `create_ct_prompts` (the templates table) and `create_constant_maps` (the polymorphic category association).

### 2. Add Catalyst::Prompt to included models

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.included_models = [User, Catalyst::Role, Catalyst::PlatformSetting, Catalyst::Prompt]
  # ... other configuration
end
```

### 3. Set the Lexxy template

The generator adds a platform setting for the default Lexxy template. Configure it under **Platform Settings → RichText Templates**.

## Using templates

### Create a template

1. Open **CT Prompts** in the admin panel and click **New CT Prompt**.
2. Fill in **Name** (slug is auto-generated), **Categories** and **Prompt** (rich text).
3. Save.

### Insert a template in a rich text field

Type `/` in any rich text editor and pick a template from the dropdown. The content is inserted as editable text.

### Filter templates by category

```ruby
Catalyst::Prompt.with_category('Estimation')

# dynamic scope, auto-generated from each category name
Catalyst::Prompt.estimation_only
Catalyst::Prompt.documentation_only
```

The `_only` suffix is added to category names to create scope methods.

## Permissions

A role sees templates in a model's rich text fields only when it has that model's `rich_text_templates` permission. The scope chosen for the permission is applied to `Catalyst::Prompt`, so declare it on `Catalyst::Prompt` and in the model's [`policy_scopes`](../access-control/roles.md).

## How it works

### Catalyst::Prompt model

```ruby
class Catalyst::Prompt < ApplicationRecord
  has_rich_text :prompt
  has_many :categories, as: :mappable, dependent: :destroy, class_name: 'ConstantMap'
  has_many :constants, through: :categories

  validates :name, :slug, presence: true, uniqueness: { case_sensitive: false }
end
```

| Field        | Description                             |
| ------------ | --------------------------------------- |
| `name`       | Template name (required, unique).       |
| `slug`       | URL-friendly identifier, from the name; a typed slug is parameterized too (`My Prompt` becomes `my-prompt`). |
| `prompt`     | Rich text content (ActionText).         |
| `created_by` | User who created the template.          |
| `updated_by` | User who last updated the template.     |

`ConstantMap` is a polymorphic join (`constant` + `mappable`) that links categories to any model.

### Lexxy integration

Rich text fields render a `<lexxy-prompt trigger="/">` element populated by `build_lexxy_prompt`, which fetches templates through the `rich_text_templates` permission's scope. The editor calls the `GET rich_text_templates` endpoint to list them.

### Dynamic scope methods

`Catalyst::Prompt.method_missing` turns any `*_only` call into `with_category(name.titleize)`, so `Catalyst::Prompt.estimation_only` means `Catalyst::Prompt.with_category('Estimation')`.

### Category assignment

Categories are assigned through the `category_ids` virtual attribute: setting it rebuilds the `ConstantMap` rows for that prompt.

## Database schema

```ruby
create_table :ct_prompts do |t|
  t.string :name, null: false
  t.citext :slug, null: false
  t.references :created_by, foreign_key: { to_table: :users }
  t.references :updated_by, foreign_key: { to_table: :users }
  t.timestamps
end

add_index :ct_prompts, :name, unique: true
add_index :ct_prompts, :slug, unique: true
```

```ruby
create_table :constant_maps do |t|
  t.references :constant, null: false
  t.references :mappable, polymorphic: true, null: false
  t.timestamps
end

add_index :constant_maps, %i[constant_id mappable_id mappable_type], unique: true
```

## Recipes

### Create a template with categories

```ruby
Catalyst::Prompt.create!(
  name: 'Project Estimation Template',
  prompt: '<h1>Project Estimation</h1><p>Enter your estimation details...</p>',
  category_ids: [1, 2] # IDs of ct_prompt_category constants
)
```

### Filter templates by category

```ruby
Catalyst::Prompt.estimation_only
Catalyst::Prompt.with_category('Documentation')
Catalyst::Prompt.estimation_only.order(created_at: :desc).limit(10)
```

### Read a template's categories

```ruby
template = Catalyst::Prompt.first
template.category_names # => "Estimation, Documentation"
template.category_ids   # => [1, 2]
```

## Requirements

- Lexxy (`~> 0.8`) for the rich text editor
- ActionText
- `pg_trgm` PostgreSQL extension (for citext)

## Troubleshooting

### Templates don't appear in the editor

- Check the user's role has the model's `rich_text_templates` permission, and that its scope returns templates.
- Check the template has at least one category.
- Check the Lexxy template platform setting is configured.

### `*_only` scope methods don't work

- Check the category exists in `ct_prompt_category` constants.
- Use the `_only` suffix: `estimation_only`.
- Check the template is associated with the category.

### Migration errors

If `constant_maps` already exists, the migration skips creating it (`return if table_exists?(:constant_maps)`).

## Related

- [Form fields](./form-fields.md)
- [Platform settings](../features/platform-settings.md)
- [Roles & Permissions](../access-control/roles.md)
