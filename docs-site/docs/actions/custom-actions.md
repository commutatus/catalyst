---
title: Custom Actions
sidebar_label: 🎬 Custom Actions
description: Add buttons, modals, forms, pages and JSON endpoints beyond CRUD with custom_action.
sidebar_position: 1
---

# Custom Actions

`custom_action` adds your own action to a model: a button, a confirmation modal, a form, a page, a link or a JSON endpoint. Its block runs your Ruby code against a record or the collection. Typical use cases:

- **State transitions** — approve, archive, publish, or soft-delete a record. For a full workflow, declare a [state machine](./state-machines.md) and the actions are built for you.
- **Quick edits** — update a subset of fields through a modal or dedicated page.
- **Exports / bulk fetches** — trigger a collection-level operation.
- **External links** — send the user to another URL related to the record.

## Quick example

```ruby
catalyst do
  custom_action name: "approve", display_name: "Approve", on: :member, verb: :patch,
                show_in: %i[index_row show_header], display_type: :modal, display_if: lambda(&:draft?),
                icon_name: "fa-regular fa-circle-check",
                modal_configuration: { title: "Approve Post", description: "Are you sure?", confirmation_text: "Approve" } do
    post = ::Post.find(params[:id])
    post.approved!
    post
  end
end
```

## Options

```ruby
custom_action(name: nil, page_title: nil, page_description: nil, display_name: nil, verb: nil, layout: nil, layout_type: nil, partial: nil, path: nil, display_type: nil, redirect_to: nil, modal_configuration: {}, url_params: {}, display_if: ->(_) { true }, route_type: nil, icon_name: "fa fa-th-large", icon_style: nil, group_name: nil, success_message: ->(_) {}, error_message: ->(_, _) {}, alert_type: :flash, show_on_index: true, on: nil, show_in: Catalyst::Model::CONFIG_OPTION_NOT_SET, &block)
```

| Option                | Type    | Description                                                                                    |
| --------------------- | ------- | ---------------------------------------------------------------------------------------------- |
| `name`                | String  | Unique identifier for the action. Used to build the route and controller method.               |
| `display_name`        | String  | Human-friendly label shown on the button/link. Falls back to `name.titleize`.                  |
| `verb`                | String  | HTTP verb: `get`, `post`, `put`, `patch`, or `delete`.                                         |
| `path`                | String  | URL path. Use `:id` for member routes (e.g. `':id/approve'`).                                  |
| `on`                  | Symbol  | Explicit execution scope: `:member` for one record or `:collection` for an authorized, filtered relation. |
| `show_in`             | Array   | UI locations: `:index_row`, `:show_header`, or `:index_header`. Use `[]` for no UI.               |
| `route_type`          | String  | Legacy alias for `on`; conflicting values raise an error.                                     |
| `display_type`        | Symbol  | How the action is rendered. See [Display types](#display-types).                               |
| `display_if`          | Proc    | Lambda receiving the record; return `true` to show the action. Also checked when the action runs. |
| `icon_name`           | String  | Font Awesome icon class, e.g. `'fa-regular fa-circle-check'`.                                  |
| `icon_style`          | String  | Inline icon style, e.g. `'--fa-primary-color: #ff6b6b;'`.                                      |
| `modal_configuration` | Hash    | Modal `title`, `description`, and `confirmation_text` for modal display types.                 |
| `page_title`          | String  | Title shown for `:page` / `:form_page` display types.                                          |
| `page_description`    | String  | Description shown for `:page` / `:form_page` display types.                                    |
| `group_name`          | String  | Groups actions together in the dropdown (see [Group Action](./group-actions.md)).              |
| `show_on_index`       | Boolean | Legacy index-row visibility option. Prefer explicit `show_in` locations.                       |
| `redirect_to`         | Proc    | Lambda returning a URL to redirect to (used by `:link`).                                       |
| `success_message`     | Proc    | Lambda receiving the record; returns an alert Hash `{ header:, body:, icon: }`. A plain String is accepted as the `body`. |
| `error_message`       | Proc    | Lambda receiving the record and its errors; returns an alert Hash `{ header:, body:, icon: }`. A plain String is accepted as the `body`. |
| `alert_type`          | Symbol  | Success alert style: `:flash` (default) or `:banner`.                                          |
| `layout_type`         | String  | `ct_association_index` or `ct_association_show` for pages that list associated records.        |
| `layout`              | String  | Layout used by `:page` actions. Defaults to `catalyst`.                                        |
| `partial`             | String  | Partial rendered by `:page` actions.                                                           |
| `url_params`          | Hash    | Extra URL parameters added to the action link.                                                 |

## How it works

```ruby
custom_action name: 'action_name', on: :member, verb: 'patch',
              path: ':id/action_name', display_type: :button do
  record = ::YourModel.find(params[:id])
  # perform the operation
  record
end
```

The block can read `params` and must return the affected record (or collection). The return value is used to render the response and to evaluate `success_message` / `error_message`. Returning a Hash or an Array renders it as JSON — that is how `display_type: :route` endpoints work.

Declare custom actions directly inside `catalyst`, outside page blocks. `on:` determines execution scope, not the page containing the button. Declarations can appear before or after `index` and `show`. After adding an action, enable its permission for each role in **Roles → Permissions**.

### Scope, placement, and routes

| Scope | Default UI locations | Default path |
| --- | --- | --- |
| `on: :member` | `[:index_row, :show_header]` | `:id/<action_name>` |
| `on: :collection` | `[:index_header]` | `<action_name>` |

`display_type: :route` defaults to `show_in: []`. An explicit `show_in` must be an array of locations compatible with the scope. A row action operates on that row's record; it is not a bulk action. Use `bulk_action` for selected rows.

`path:` is optional. A custom member path must contain a `:id` segment; a collection path must not. Names must be unique across custom, bulk, and generated submit actions on the same model.

Collection handlers receive the permission-scoped relation, with index filters applied and without index pagination:

```ruby
custom_action name: "filtered_count", on: :collection, verb: :get,
              show_in: [], display_type: :route do |records|
  {count: records.count}
end
```

Hashes, arrays, and returned Active Record relations are rendered as JSON. Collection buttons can return these values to browser requests too. Do not replace `records` with an unscoped `Model.all`, which would discard permission and filter restrictions.

### Existing declarations

Nested `custom_action` declarations, `route_type:`, explicit paths, and `show_on_index:` remain supported. To migrate, move the declaration outside the page block, replace `route_type:` with `on:`, and express placement with `show_in:`. The `form` and `on_submit` blocks remain unchanged.

## Display types

The `display_type` option controls how the action is presented:

- **`:button`** — A button that submits directly and runs the block. Best for one-click state changes.
- **`:modal`** — Shows a confirmation modal before submitting. Configure copy via `modal_configuration`.
- **`:form_modal`** — Opens a modal containing a form. Requires a `form` block and an `on_submit` block.
- **`:page`** — Renders a dedicated page. Use `page_title` / `page_description`.
- **`:form_page`** — A full-page form. Requires a `form` block and an `on_submit` block.
- **`:link`** — Renders a link to an external/related URL via `redirect_to`.
- **`:icon_only`** — Renders only the icon with no label.
- **`:route`** — No UI: exposes the block as an endpoint; a Hash or Array return is rendered as JSON.

## Recipes

### Button action

Runs immediately when clicked. Here `display_if` hides the action unless the record is a draft.

```ruby
custom_action name: 'activate', display_name: 'Activate', on: :member, verb: 'post',
              icon_name: 'fa-regular fa-power-off', path: ':id/activate',
              display_type: :button, display_if: ->(df) { !df.is_active? } do
  demo_form = ::DemoForm.find(params[:id])
  demo_form.update!(is_active: true)
  demo_form
end
```

### Modal action

Prompts the user to confirm before running the block.

```ruby
custom_action name: 'approve', display_name: 'Approve', on: :member, verb: 'patch',
              icon_name: 'fa-regular fa-circle-check', path: ':id/approve',
              display_type: :modal, display_if: lambda(&:draft?),
              modal_configuration: { title: 'Approve Demo Form',
                                     description: 'Are you sure you want to approve this demo form?',
                                     confirmation_text: 'Approve' } do
  demo_form = ::DemoForm.find(params[:id])
  demo_form.approved!
  demo_form
end
```

### Form modal action

Collects input through a form rendered in a modal. Requires both a `form` block (defining the fields) and an `on_submit` block (handling the update).

```ruby
custom_action name: 'assign_user', display_name: 'Assign User', verb: 'post', on: :member,
              icon_name: 'fa-regular fa-user', display_type: :form_modal,
              path: ':id/assign_user',
              modal_configuration: { title: 'Select User', confirmation_text: 'Assign' } do
  form do
    section '' do
      alert_box body: 'This will assign a new user to the demo form.', type: :info
      form_field :user_id, input_type: :radio_button_group, helper_method: :select_options_for_user, label: 'User'
    end
  end
  on_submit do
    @demo_form = ::DemoForm.find(params[:id])
    @demo_form.update!(user_id: params.dig(:demo_form, :user_id))
    @demo_form
  end
end
```

> **Note:** For `:form_modal` and `:form_page`, the `form` block is mandatory. Submitted params are nested under the model name, e.g. `params[:demo_form][:user_id]`.

### Form page action

Renders a dedicated page containing the form instead of a modal. Declare the fields in a `form` block and handle the submit in `on_submit`. The action itself is a `GET` route that renders the page; submitting hits an auto-generated `<name>_update` action with the given `verb` and `path`.

```ruby
custom_action name: 'quick_edit', display_name: 'Quick Edit',
              page_title: 'Quick Edit Form', page_description: 'Update the demo form details',
              on: :member, verb: 'post',
              icon_name: 'fa-regular fa-pen-to-square', path: ':id/quick_edit',
              display_type: :form_page do
  form do
    section '' do
      form_field :name, input_type: :string, label: 'Form Name'
      form_field :status, input_type: :single_select,
                         helper_method: :select_options_for_demo_form_status, label: 'Status'
      form_field :description, input_type: :text, label: 'Description'
    end
  end
  on_submit do
    @demo_form = ::DemoForm.find(params[:id])
    @demo_form.update!(name: params.dig(:demo_form, :name),
                       status: params.dig(:demo_form, :status),
                       description: params.dig(:demo_form, :description))
    @demo_form
  end
end
```

### Collection action

Use `on: :collection` for actions that operate on the whole collection rather than a single record. These paths do not include `:id`.

```ruby
custom_action name: 'export_all', display_name: 'Export All', on: :collection, verb: 'get',
              icon_name: 'fa-regular fa-download', path: 'export_all',
              display_type: :button do |records|
  records
end
```

### Styled action

Customize the icon appearance with `icon_style`.

```ruby
custom_action name: 'styled_action', display_name: 'Styled Action', on: :member, verb: 'post',
              icon_name: 'fa-regular fa-palette',
              icon_style: '--fa-primary-color: #ff6b6b; --fa-secondary-color: #4ecdc4;',
              path: ':id/styled_action', display_type: :button do
  demo_form = ::DemoForm.find(params[:id])
  demo_form
end
```

### Custom success and error messages

`success_message` and `error_message` are lambdas that return an alert Hash with `:header`, `:body`, and `:icon` keys — a plain String is accepted as the `:body`. `success_message` receives the record; `error_message` receives the record and its `errors`. Any key you omit falls back to a sensible default.

```ruby
custom_action name: 'approve', display_name: 'Approve', on: :member, verb: 'patch',
              icon_name: 'fa-regular fa-circle-check', path: ':id/approve',
              display_type: :button,
              success_message: lambda { |demo_form|
                { header: 'Approved', body: "#{demo_form.name} was approved.", icon: 'fa fa-check-circle' }
              },
              error_message: lambda { |_demo_form, errors|
                { header: 'Approval failed', body: errors.full_messages.to_sentence, icon: 'fa fa-circle-xmark' }
              } do
  demo_form = ::DemoForm.find(params[:id])
  demo_form.approved!
  demo_form
end
```

Plain strings in `:header` and `:body` are escaped, so record data is safe to interpolate. To add a link or other markup, build it with Rails tag helpers such as `link_to`, `content_tag` and `safe_join`. Messages keep only basic tags (links, lists, icons and text formatting) and their `class`, `href`, `target`, `rel` and `aria-hidden` attributes.

```ruby
success_message: lambda { |demo_form|
  helpers = ActionController::Base.helpers
  { body: helpers.safe_join([demo_form.name, " was approved. ", helpers.link_to("View report", "/reports")]) }
}
```

### Observing action outcomes

Each time a custom or bulk action's block runs, Catalyst publishes an `action.catalyst` event through `ActiveSupport::Notifications`. Subscribe to it to log or measure actions; the [spec helpers](../getting-started/testing.md) use it to tell whether an action succeeded.

```ruby
ActiveSupport::Notifications.subscribe("action.catalyst") do |*, payload|
  Rails.logger.info("#{payload[:model]}##{payload[:action]} failed for #{payload[:failed_ids]}") if payload[:failed_ids].any?
end
```

| Key             | Example                                          | Notes                                                     |
| --------------- | ------------------------------------------------ | --------------------------------------------------------- |
| `model`         | `"Invoice"`                                      |                                                           |
| `action`        | `"approve"`                                      | A `:form_page` action reports its `<name>_update` action. |
| `action_type`   | `"custom"` or `"bulk_action"`                    |                                                           |
| `succeeded_ids` | `[12]`                                           | Empty for a collection action.                            |
| `failed_ids`    | `[13]`                                           |                                                           |
| `errors`        | `[{ids: [13], message: "Total can't be blank"}]` | One entry per message, with the records it applies to.    |

## Related

- [Group Action](./group-actions.md) — group multiple custom actions under a common heading.
- [Bulk Action](./bulk-actions.md) — run an action across multiple selected records.
- [Adding Alert](./alerts.md) — configure success and error alerts.
