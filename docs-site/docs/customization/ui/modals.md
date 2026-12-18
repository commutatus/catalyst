---
title: "Modals"
sidebar_label: 🪟 Modals
description: "Render Bootstrap 6 dialogs in Catalyst views with the Modal component."
sidebar_position: 4
doc_type: helper
---

# Modals

`Catalyst::UI::Modal::Component` renders a Bootstrap 6 `<dialog class="dialog">` with Catalyst's header, close button, body and footer. Every dialog in the engine uses it, so use it in custom views too instead of writing dialog markup by hand.

## Quick example

```slim
button.btn-danger type="button" data-bs-toggle="dialog" data-bs-target="#archiveModal" Archive

= render Catalyst::UI::Modal::Component.new(id: "archiveModal", title: "Archive record") do |modal|
  - modal.with_body do
    p.mb-0 Archived records are hidden from the index page.
  - modal.with_footer do
    = render Catalyst::UI::Button::Component.new(label: "Cancel", variant: :secondary, data: { bs_dismiss: "dialog" })
    = render Catalyst::UI::Button::Component.new(label: "Archive", variant: :danger)
```

## Options

| Option        | Default | Description                                                                                     |
| ------------- | ------- | ----------------------------------------------------------------------------------------------- |
| `id`          | —       | Required. The dialog's id, used by `data-bs-target`. The title gets `"#{id}-label"`.            |
| `title`       | `nil`   | Title shown in the header. Without a title (and no `header` slot) the header row is left out.   |
| `size`        | `:md`   | One of `sm`, `md`, `lg`, `xl`, `fullscreen`.                                                    |
| `scrollable`  | `false` | Adds `dialog-scrollable`, so a long body scrolls inside the dialog.                              |
| `title_attrs` | `{}`    | Extra attributes for the title element, e.g. `{ class: "fw-medium", data: { section: "x" } }`. |
| `**html_attrs`| —       | Any other attributes (`class`, `data`, `aria`, …) are added to the `<dialog>`.                  |

`aria-labelledby` points at the title when there is one. Pass your own `aria:` when there isn't.

## Slots

| Slot      | Renders in      | Use for                                                                 |
| --------- | --------------- | ----------------------------------------------------------------------- |
| `header`  | `.dialog-header`| A custom header that replaces the default title and close button.       |
| `body`    | `.dialog-body`  | The dialog's content.                                                   |
| `footer`  | `.dialog-footer`| Action buttons.                                                         |
| (block)   | the `<dialog>`  | Content placed directly in the dialog, e.g. markup that brings its own `.dialog-body`. |

## Recipes

### A form that submits from the footer

Wrap the dialog in the form, so the footer's submit button belongs to it:

```slim
= form_with model: @note do |f|
  = render Catalyst::UI::Modal::Component.new(id: "noteModal", title: "Add note") do |modal|
    - modal.with_body do
      = f.text_area :body, class: "form-control"
    - modal.with_footer do
      = f.submit "Save", class: "btn-cta"
```

### A custom header

```slim
= render Catalyst::UI::Modal::Component.new(id: "exportModal") do |modal|
  - modal.with_header do
    .w-100
      .d-flex.justify-content-between.align-items-center
        h5.dialog-title Export settings
        button.btn-close type="button" data-bs-dismiss="dialog" aria-label="Close"
      = render Catalyst::UI::Alert::Component.new(type: :info, body: "Exports are emailed to you.", class: "mt-5")
  - modal.with_body do
    p.mb-0 Pick the columns to export.
```

## Related

- [Alerts](./alerts.md)
- [Drawers](./drawers.md)
- [UI](./index.md)
