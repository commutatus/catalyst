---
title: Reusable Blocks
sidebar_label: ♻️ Reusable Blocks
description: Define a piece of DSL once as a proc in an autoloaded module and reuse it in many models with use_block.
sidebar_position: 11
---

# Reusable Blocks

`use_block` runs a shared piece of DSL wherever you call it inside a `catalyst` block. Define the block once as a proc constant in an autoloaded module; it can add anything the surrounding DSL accepts: columns, fields, sections or custom actions.

## Quick example

```ruby
# app/models/concerns/catalyst/admin/blocks/log_details.rb
module Catalyst
  module Admin::Blocks
    module LogDetails
      SECTION = proc do |label: "Log Details"|
        section label do
          field :created_at, field_type: :date, format: "%d %b, %Y"
          field :updated_at, field_type: :date, format: "%d %b, %Y"
        end
      end
    end
  end
end

# app/models/concerns/catalyst/admin/post.rb
show page_title: :title do
  tab :profile, "" do
    use_block Catalyst::Admin::Blocks::LogDetails::SECTION
  end
end

# app/models/concerns/catalyst/admin/comment.rb
show page_title: :id do
  tab :profile, "" do
    use_block Catalyst::Admin::Blocks::LogDetails::SECTION, label: "History"
  end
end
```

## Options

```ruby
use_block(block, *args, **options)
```

| Name                 | Type   | Default | Description                                    |
| -------------------- | ------ | ------- | ---------------------------------------------- |
| `block`              | `Proc` | —       | The shared block to run.                       |
| `*args`, `**options` | any    | —       | Passed on to the block, for per-model options. |

- `use_block` works in a model block, a page block (`index`, `show`, ...), `tab`, `section` and `row`.
- Put shared blocks under `app/models/concerns/catalyst/admin/blocks/` so they reload in development like the model concerns that use them.
- A block used by one model only can be a constant on that model's concern.
- Passing anything other than a proc raises `ArgumentError`.

## Recipes

### Share custom actions with a per-model condition

```ruby
# app/models/concerns/catalyst/admin/blocks/approval.rb
module Catalyst
  module Admin::Blocks
    module Approval
      ACTIONS = proc do |reject_if: ->(record) { record.pending? }|
        model_class = ar_model
        custom_action name: "reject", route_type: "member", verb: "patch", path: ":id/reject",
          display_type: :button, display_if: reject_if do
          model_class.find(params[:id]).tap(&:reject)
        end
      end
    end
  end
end

show page_title: :name do
  use_block Catalyst::Admin::Blocks::Approval::ACTIONS, reject_if: ->(record) { record.pending? || record.approved? }
end
```

`ar_model` is the model the block is used in, whether `use_block` is called in a page, `tab`, `section` or `row`. Assign it to a local before using it inside callbacks such as `on_submit` or `display_if`, which run later in another context.

## Related

- [Sections](./sections.md)
- [Tabs](./tabs.md)
- [Custom actions](../actions/custom-actions.md)
