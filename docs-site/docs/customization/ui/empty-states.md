---
title: "Empty states"
sidebar_label: 🫙 Empty states
description: "Show an icon, message and actions when a section has nothing to display."
sidebar_position: 7
doc_type: helper
---

# Empty states

`Catalyst::UI::EmptyState::Component` renders a centred icon, title, description and optional actions for a section that has nothing to show. The has-one tabs use it when there is no record yet and when the user may not view the record.

## Quick example

```slim
= render Catalyst::UI::EmptyState::Component.new(icon: "fa-regular fa-file-circle-plus",
  title: "No Record Added Yet",
  description: "Create a record to manage and view its details here.") do |state|
  - state.with_actions do
    = render Catalyst::UI::Button::Component.new(label: "Add", icon: "fa-regular fa-plus", href: new_record_path)
```

## Options

| Option         | Default                      | Description                                                        |
| -------------- | ---------------------------- | ------------------------------------------------------------------ |
| `title`        | —                            | Required. The heading.                                             |
| `description`  | `nil`                        | Text under the heading.                                            |
| `icon`         | `"fa-regular fa-folder-open"`| Icon class shown above the heading.                                |
| `**html_attrs` | —                            | Any other attributes (`class`, `data`, …) are added to the container. |

## Slots

| Slot      | Use for                                        |
| --------- | ---------------------------------------------- |
| `actions` | Buttons or links shown under the description.  |

## Related

- [UI](./index.md)
