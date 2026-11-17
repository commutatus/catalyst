---
title: "Buttons"
sidebar_label: 🔘 Buttons
description: "cm-admin's button classes, built on Bootstrap and scoped under .cm-admin."
sidebar_position: 2
doc_type: helper
---

# Buttons

cm-admin ships its own button classes on top of Bootstrap 6. They apply `btn-sm` sizing, icon spacing and the app's color variables for a consistent look.

:::warning Important
**Do not use Bootstrap button classes directly** (e.g., `btn-outline theme-primary`, `btn-solid theme-primary`). Always use CmAdmin's custom button classes listed below to maintain design consistency.
:::

## Quick example

```html
<button class="btn-cta">Save Changes</button>
<button class="btn-primary">Edit</button>
<button class="btn-secondary">Cancel</button>
<button class="btn-danger">Delete</button>

<button class="btn-cta">
  <i class="fa fa-save"></i>
  Save
</button>
```

## Available button classes

| Class             | Look                       | Use for                                       |
| ----------------- | -------------------------- | --------------------------------------------- |
| `btn-cta`         | Solid primary background   | The one main action on a page (Save, Create)  |
| `btn-primary`     | Primary outline            | Secondary important actions (Edit)            |
| `btn-secondary`   | Dark outline               | Cancel, back, less prominent actions          |
| `btn-ghost`       | Light grey background      | Tertiary actions, inside cards                |
| `btn-transparent` | No background or border    | Icon-only buttons, minimal UI                 |
| `btn-danger`      | Red outline                | Destructive actions only (Delete)             |
| `btn-link`        | Link colour with underline | Actions that should look like links           |
| `btn-dark`        | Dark outline               | Neutral actions on light backgrounds          |
| `btn-loading`     | Disabled solid primary     | Actions in progress (includes disabled state) |

### Preview

![Button Classes Demo](/img/buttons-demo.png)

## Usage

Use the class on a plain `<button>` or link. All button classes include `btn-icon-spacing`, which spaces an icon next to the text:

```html
<button class="btn-danger">
  <i class="fa fa-trash"></i>
  Delete
</button>
```

## Related

- [UI](./index.md)
- [Variables](./variables.md)
