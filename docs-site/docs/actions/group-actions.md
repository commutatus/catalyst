---
title: Group Actions
sidebar_label: 👥 Group Actions
description: Group custom and bulk actions with action_group or group_name.
sidebar_position: 3
---

# Group Actions

Group related [custom actions](./custom-actions.md) under a single dropdown, either by wrapping them in `action_group` or by giving them the same `group_name`.

## Quick example

```ruby
catalyst do
  action_group "Status", icon_name: "fa-regular fa-flag" do
    custom_action name: "approve", on: :member, verb: "patch", path: ":id/approve", display_type: :button do
      ::Post.find(params[:id]).tap(&:approved!)
    end
    custom_action name: "reject", on: :member, verb: "patch", path: ":id/reject", display_type: :button do
      ::Post.find(params[:id]).tap(&:rejected!)
    end
    bulk_action name: "bulk_approve", display_name: "Approve selected", display_type: :button do |id|
      ::Post.find(id).approved!
    end
  end
end
```

## Options

```ruby
action_group(name, icon_name: "fa fa-list", icon_style: nil, &block)
```

| Name         | Type     | Default         | Description                       |
| ------------ | -------- | --------------- | --------------------------------- |
| `name`       | `String` | required        | Label of the dropdown.            |
| `icon_name`  | `String` | `"fa fa-list"`  | Font Awesome icon of the group.   |
| `icon_style` | `String` | `nil`           | Inline style for the group icon.  |

Declare groups directly inside `catalyst`, outside page blocks. Both `custom_action` and `bulk_action` join the group. Custom actions retain their own explicit `on:` scope and `show_in:` placement; the group does not infer either.

Member actions appear together in row menus and show headers; collection actions appear together in index headers, including mobile controls. Bulk actions appear under group headings in the selected-row toolbar, separate from custom actions. Group headings use the group's icon; individual actions retain their own icons.

Nested groups restore the enclosing group when they finish, and actions declared after a group remain ungrouped. Empty or unauthorized groups do not produce headings.

## Recipes

### Group without a block

Actions with the same `group_name` are grouped together, even when declared apart:

```ruby
custom_action name: "approve", group_name: "Status", on: :member, verb: "patch",
              path: ":id/approve", display_type: :button do
  ::Post.find(params[:id]).tap(&:approved!)
end
```

## Related

- [Custom actions](./custom-actions.md)
- [Bulk actions](./bulk-actions.md)
