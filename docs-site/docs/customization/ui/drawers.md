---
title: "Drawers"
sidebar_label: 🗄️ Drawers
description: "Render side drawers in Catalyst views with the Drawer component."
sidebar_position: 6
doc_type: helper
---

# Drawers

`Catalyst::UI::Drawer::Component` renders a Bootstrap 6 `<dialog class="drawer">` with Catalyst's look: a 640px panel flush with the viewport edge, a close button outside its edge, a title and a body. The engine's drawer forms and drawer show pages use it.

## Quick example

```slim
button.btn-primary type="button" data-bs-toggle="drawer" data-bs-target="#notesDrawer" Notes

= render Catalyst::UI::Drawer::Component.new(id: "notesDrawer", title: "Notes") do
  .p-7
    p.mb-0 Notes about this record.
```

## Options

| Option         | Default | Description                                                                                 |
| -------------- | ------- | ------------------------------------------------------------------------------------------- |
| `id`           | —       | Required. The drawer's id, used by `data-bs-target`. The title gets `"#{id}-title"`.        |
| `title`        | `nil`   | Title shown in the header.                                                                  |
| `placement`    | `:end`  | `end` (right) or `start` (left).                                                            |
| `body_attrs`   | `{}`    | Attributes for the `.drawer-body`, e.g. an `id` to target with a Turbo Stream.              |
| `**html_attrs` | —       | Any other attributes (`class`, `data`, …) are added to the `<dialog>`.                      |

The block content renders inside `.drawer-body`.

## Recipes

### Open a drawer from script

```js
bootstrap.Drawer.getOrCreateInstance(document.getElementById("notesDrawer")).show();
```

## Related

- [Modals](./modals.md)
- [UI](./index.md)
