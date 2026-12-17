---
title: Edit Page
sidebar_label: ✏️ Edit Page
description: Configure the update form with edit.
sidebar_position: 4
---

# Edit Page

`edit` configures the form used to update a record. It takes the same layout and fields as [`new`](./new-page.md).

## Quick example

```ruby
edit page_title: :title, page_description: "Enter all details to edit Post" do
  section "Details" do
    form_field :title, input_type: :string
    form_field :body, input_type: :rich_text
  end
end
```

## Options

```ruby
edit(display_name: "Edit", page_title: nil, page_description: nil, partial: nil, redirect_to: nil, display_if: ->(_arg) { true })
```

| Name               | Type               | Default            | Description                                                    |
| ------------------ | ------------------ | ------------------ | -------------------------------------------------------------- |
| `display_name`     | `String`           | `"Edit"`           | Label of the Edit button.                                      |
| `page_title`       | `String \| Symbol` | `"Edit <Models>"`  | Page title. A symbol calls that method on the record.          |
| `page_description` | `String`           | `nil`              | Text below the title.                                          |
| `partial`          | `String`           | `nil`              | Render this partial instead of the default form.               |
| `redirect_to`      | `Proc`             | `nil`              | Lambda receiving the updated record; returns the URL to go to. |
| `display_if`       | `Proc`             | `->(_arg) { true }` | Lambda receiving the record; return `false` to hide Edit and refuse updates. |

## Recipes

### Redirect after update

```ruby
edit redirect_to: ->(current_object) { "/pages/#{current_object.id}" } do
  section "Details" do
    form_field :title
  end
end
```

### Split the form into steps

Use `step` blocks exactly as in [`new`](./new-page.md#split-the-form-into-steps). The record is updated only when the final step is saved. See [Progressive Forms](../actions/progressive-form.md).

## Related

- [Form fields](../fields/form-fields.md)
- [Nested form fields](./nested-form-fields.md)
- [Rows](./rows.md) and [Sections](./sections.md)
- [Show/hide fields conditionally](../fields/conditional-fields.md)
