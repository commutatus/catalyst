---
title: Reusable Blocks
sidebar_label: ♻️ Reusable Blocks
description: Define a piece of DSL once with CmAdmin.define_block and reuse it in many models with use_block.
sidebar_position: 11
---

# Reusable Blocks

`CmAdmin.define_block` registers a piece of DSL once; `use_block` runs it wherever you call it inside a `cm_admin` block. A block can add anything the surrounding DSL accepts: columns, fields, sections or custom actions.

## Quick example

```ruby
# config/initializers/cm_admin_blocks.rb
CmAdmin.define_block :log_details do |label: "Log Details"|
  cm_section label do
    field :created_at, field_type: :date, format: "%d %b, %Y"
    field :updated_at, field_type: :date, format: "%d %b, %Y"
  end
end

# app/models/concerns/cm_admin/post.rb
cm_show page_title: :title do
  tab :profile, "" do
    use_block :log_details
  end
end

# app/models/concerns/cm_admin/comment.rb
cm_show page_title: :id do
  tab :profile, "" do
    use_block :log_details, label: "History"
  end
end
```

## Options

```ruby
CmAdmin.define_block(name, &block)
use_block(name, *args, **options)
```

| Name                 | Type             | Default | Description                                                  |
| -------------------- | ---------------- | ------- | ------------------------------------------------------------ |
| `name`               | `Symbol`, `Proc` | —       | Name given to `CmAdmin.define_block`, or a proc to evaluate. |
| `*args`, `**options` | any              | —       | Passed on to the block, for per-model options.               |

- `use_block` works in a model block, a page block (`cm_index`, `cm_show`, ...), `tab`, `cm_section` and `row`.
- Define blocks in an initializer so they exist before models are configured.
- Using an undefined name raises `CmAdmin::Error`.
- Defining the same name twice from different places raises `ArgumentError`.

## Recipes

### Share custom actions with a per-model condition

```ruby
CmAdmin.define_block :approval_actions do |reject_if: ->(record) { record.pending? }|
  model_class = ar_model
  custom_action name: "reject", route_type: "member", verb: "patch", path: ":id/reject",
    display_type: :button, display_if: reject_if do
    model_class.find(params[:id]).tap(&:reject)
  end
end

cm_show page_title: :name do
  use_block :approval_actions, reject_if: ->(record) { record.pending? || record.approved? }
end
```

`ar_model` is the model the block is used in. Assign it to a local before using it inside nested blocks such as `cm_section` or `on_submit`, which run in another context.

## Related

- [Sections](./sections.md)
- [Tabs](./tabs.md)
- [Custom actions](../actions/custom-actions.md)
