---
title: "Alerts"
sidebar_label: 📣 Alerts
description: "Render Bootstrap 6 alerts in Catalyst views with the Alert component."
sidebar_position: 5
doc_type: helper
---

# Alerts

`Catalyst::UI::Alert::Component` renders a Bootstrap 6 `.alert.theme-<type>` with an optional icon, heading and body. The engine renders every alert with it: `alert_box` banners, flash and custom action messages, form errors and the auth pages. To add alerts to show pages from the model DSL, use [`alert_box`](../../actions/alerts.md) instead.

## Quick example

```slim
= render Catalyst::UI::Alert::Component.new(header: "Saved", body: "The leave request was approved.", type: :success)
```

## Options

| Option         | Default | Description                                                                                                  |
| -------------- | ------- | ------------------------------------------------------------------------------------------------------------ |
| `header`       | `nil`   | Bold heading. Rendered as HTML, so escape user input with `h(...)`.                                          |
| `body`         | `nil`   | Body text, rendered as HTML. Block content takes precedence when given.                                      |
| `type`         | `:info` | One of `info`, `primary`, `secondary`, `accent`, `success`, `warning`, `danger`, `inverse`.                  |
| `icon`         | `nil`   | Icon class. `nil` uses the type's icon (circle-check, triangle-exclamation, exclamation-circle or circle-info). `false` renders no icon. |
| `wrapper`      | `true`  | `false` renders only the icon and content, for markup that brings its own `.alert`.                          |
| `**html_attrs` | —       | Any other attributes (`class`, `role`, `data`, …) are added to the `.alert`.                                 |

## Recipes

### A plain message without an icon

Flash messages use this, so they look the same as plain `.alert` markup:

```slim
- if flash[:notice].present?
  = render Catalyst::UI::Alert::Component.new(type: :success, icon: false, role: "status") do
    = flash[:notice]
```

### A list of errors

```slim
= render Catalyst::UI::Alert::Component.new(type: :danger, icon: "fa fa-exclamation-triangle", header: h("Error: unable to save #{@record.class.name.downcase}"), role: "alert") do
  ul
    - @record.errors.full_messages.each do |message|
      li = message
```

## Related

- [Alert boxes on show pages](../../actions/alerts.md)
- [Modals](./modals.md)
- [UI](./index.md)
