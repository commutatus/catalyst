---
title: Inline Edit
sidebar_label: ✏️ Inline Edit
description: Edit a column or show field in place, without opening the edit form.
sidebar_position: 8
---

# Inline Edit

## Overview

Inline editing lets admins update a record's attribute directly on the index table or show page, without opening the edit form. It is on by default for every column and field whose `field_type` supports it (see [Supported fields](#supported-fields)); the value becomes editable wherever the [requirements](#supported-fields) below are met. Turn it off per column or field with `inline_edit: false`, or pass a hash to configure the editor:

```ruby
column :title                                                 # editable by default
column :status, field_type: :badge, inline_edit: { type: :dropdown }
field :notes, field_type: :text, inline_edit: false           # never editable in place
```

Hovering an editable value outlines it and shows a pencil (or a chevron for dropdowns and toggles). Changes save straight away through the record's regular update endpoint (`PATCH :id`) as JSON — the same action, authorization, validations, and callbacks as the edit form, with the submitted params sliced down to just the edited field.

## Configuration

`inline_edit` accepts `true`, `false` or a `Hash`. Leaving it out is the same as `true` for a supported `field_type`, and the same as `false` otherwise:

| Option                  | Type     | Description                                                                                              |
| ----------------------- | -------- | -------------------------------------------------------------------------------------------------------- |
| `type`                  | `Symbol` | Editor to render: `:input`, `:textarea`, `:toggle`, or `:dropdown`. When omitted, it is picked from `field_type` (see below). |
| `collection` / `options` | `Array`  | `[label, value]` pairs for a `:dropdown` editor.                                                          |
| `helper_method`         | `Symbol` | Method in `custom_helper.rb` returning `[label, value]` pairs for a `:dropdown` editor. Receives `record` and `field_name`. |

### Default editor per field type

| `field_type`                              | Default editor                                                                   |
| ----------------------------------------- | -------------------------------------------------------------------------------- |
| `:boolean`                                | `:toggle`                                                                        |
| `:enum`, `:badge`                         | `:dropdown` — options fall back to the model's enum keys when none are provided   |
| `:text`                                   | `:textarea`                                                                      |
| `:string`, `:integer`, `:decimal`         | `:input` — a number input for `:integer` and `:decimal`                           |

## Supported fields

- `field_type` must be one of `:string`, `:text`, `:integer`, `:decimal`, `:boolean`, `:enum`, or `:badge`. Other field types — including `:association` — are never editable by default, and an explicit `inline_edit:` on them raises an `ArgumentError` when the DSL loads.
- `id`, `created_at`, and `updated_at` are never editable by default, and an explicit `inline_edit:` on them also raises an `ArgumentError`.
- The field must appear on the model's `edit` form — a field deliberately left off the edit form (or hidden there by `display_if` for that record) can't be updated inline either. When the model has no `edit`, the edit form falls back to all attributes, so everything counts as present.
- The record must respond to `field_name=` — the attribute must be writable on the record itself. Columns or fields backed by associations or read-only/delegated methods silently render as plain text.
- The user must pass the same checks as the record's Edit action: the `edit` permission, its scope (e.g. "User Only"), and the edit action's `display_if`. Without them, the value renders as plain text with no editor.

:::note
An invalid `type` or an unsupported `field_type` fails fast at boot. A read-only attribute, a missing `edit` permission or a dropdown with no options degrades gracefully — the value is shown without an editor.
:::

## Interactions

- **Input** — click the value to edit it in place. `Enter`, the ✓ button or clicking away saves; `Esc` or ✕ cancels. A validation error keeps the editor open with the message underneath. Number fields reject anything that is not a number before saving.
- **Textarea** — works like the input for multi-line text: `Enter` saves and `Shift+Enter` adds a line.
- **Dropdown** — click the value and pick an option; it saves immediately. Badge fields list their options as badges.
- **Toggle** — the value shows as Yes / No; click it to open a menu with a switch. Flipping the switch saves immediately.
- Dropdown and toggle saves also show a success toast with an **Undo** button, for 6 seconds.
- While saving, a spinner shows in the value; a saved value flashes green with a ✓. A failed save reverts the value, outlines it in red and offers **Retry**.
- Empty values show `—`, and `+ Add <field>` on hover.
- When the first column of a table is editable, a small open icon next to it still links to the record.
- On associated tables, the flag is read from the model that declared the column (the parent's tab action), while the edit-form and permission checks run against the row's own model — so a parent can make a child's field editable without the child flagging it on its own views.

## Example

```ruby
index do
  column :title, inline_edit: true
  column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, inline_edit: true
  column :published, field_type: :boolean, inline_edit: true
  column :priority, field_type: :enum,
    inline_edit: { type: :dropdown, collection: [['Low', 'low'], ['High', 'high']] }
end

show page_title: :title do
  tab :profile, '' do
    section 'Details' do
      field :title, inline_edit: true
      field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, inline_edit: true
    end
  end
end
```

The same `inline_edit` option works on `column`s inside associated-table tabs on the show page.
