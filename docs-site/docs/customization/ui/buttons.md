---
title: "Buttons"
sidebar_label: 🔘 Buttons
description: "Catalyst's button classes and Button component, built on Bootstrap and scoped under .catalyst."
sidebar_position: 2
doc_type: helper
---

# Buttons

Catalyst ships its own button classes on top of Bootstrap 6. They apply `btn-sm` sizing, icon spacing and the app's color variables for a consistent look.

:::warning Important
**Do not use Bootstrap button classes directly** (e.g., `btn-outline theme-primary`, `btn-solid theme-primary`). Always use Catalyst's custom button classes listed below to maintain design consistency.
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

## Button component

`Catalyst::UI::Button::Component` is the ViewComponent for buttons. Prefer it over `button_tag`/`submit_tag` in Catalyst views — it applies the variant classes above and carries its own loading state, so no separate spinner markup is needed.

```slim
= render Catalyst::UI::Button::Component.new(label: 'Save', variant: :cta, type: :submit)
```

| Option         | Default    | Description                                                                                 |
| -------------- | ---------- | ------------------------------------------------------------------------------------------- |
| `label`        | `nil`      | Button text. Block content takes precedence when given.                                      |
| `variant`      | `:primary` | One of `cta`, `primary`, `secondary`, `ghost`, `transparent`, `danger`, `link`, `dark`.       |
| `icon`         | `nil`      | Icon class rendered before the label, e.g. `'fa-solid fa-check'`.                            |
| `href`         | `nil`      | When set, renders an `<a>` instead of a `<button>`.                                          |
| `type`         | `:button`  | `button`, `submit`, or `reset`.                                                              |
| `disabled`     | `false`    | Adds the native `disabled` attribute.                                                        |
| `loading`      | `false`    | Renders the loading state: `aria-busy`, `aria-disabled` and the spinner.                     |
| `loading_text` | `nil`      | Text swapped in while loading. `nil` keeps the label + spinner. |

### Loading state

The button owns its loading state — the submit controllers (`submit-loading`, `form-validation`, `custom-form-submit`) flip `aria-busy` and `aria-disabled` on the button itself at submission time. CSS then reveals the spinner and swaps in `loading_text` without the button leaving the layout, so there is no size flicker.

`aria-disabled` is used rather than the `disabled` attribute so the button keeps focus while a submission is in flight. Pass `loading_text` whenever a button can enter a loading state:

```slim
= render Catalyst::UI::Button::Component.new(label: 'Save Changes', variant: :cta, type: :submit, loading_text: 'Submitting...')
```

## Related

- [UI](./index.md)
- [Variables](./variables.md)
