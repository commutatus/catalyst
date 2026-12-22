---
title: New Page
sidebar_label: ➕ New Page
description: Configure the create form with new.
sidebar_position: 3
---

# New Page

`new` configures the form used to create a record.

## Quick example

```ruby
new page_title: "Add Post", page_description: "Enter all details to add Post" do
  section "Details" do
    form_field :title, input_type: :string
    form_field :body, input_type: :rich_text
  end
end
```

## Options

```ruby
new(display_name: "Add", page_title: nil, page_description: nil, partial: nil, redirect_to: nil, allow_create_action: -> { true }, dynamic: false)
```

| Name                  | Type        | Default       | Description                                                       |
| --------------------- | ----------- | ------------- | ----------------------------------------------------------------- |
| `display_name`        | `String`    | `"Add"`       | Label of the Add button.                                          |
| `page_title`          | `String`    | `nil`         | Page title.                                                       |
| `page_description`    | `String`    | `nil`         | Text below the title.                                             |
| `partial`             | `String`    | `nil`         | Render this partial instead of the default form.                  |
| `redirect_to`         | `Proc`      | `nil`         | Lambda receiving the created record; returns the URL to go to.    |
| `allow_create_action` | `Proc`      | `-> { true }` | Lambda controlling whether the Add button is shown.               |
| `dynamic`             | `Boolean \| Proc` | `false` | Run the block per request with `record` and `associated_record`. See below. |

## Recipes

### Redirect after create

```ruby
new display_name: "Add Post", redirect_to: ->(current_object) { "/pages/#{current_object.id}" } do
  section "Details" do
    form_field :title
  end
end
```

### Split the form into steps

```ruby
new page_title: "Add Post" do
  step "Basic details" do
    section "Details" do
      form_field :title, input_type: :string
    end
  end

  step "Content" do
    section "Content" do
      form_field :body, input_type: :rich_text
    end
  end
end
```

Steps are shown in declaration order with Back/Next navigation, and each step is validated on its own. The record is created after the final step. See [Progressive Forms](../actions/progressive-form.md).

### Build the whole form per record

With `dynamic: true` the block runs on each request instead of once when the model loads, and receives `(record, associated_record)`. Use it when the sections themselves depend on the record. Every section in a dynamic form is [dynamic](./sections.md#dynamic-sections), so section blocks receive the same two values.

```ruby
new dynamic: true do |record, associated_record|
  section "Job" do
    form_field :job_id, input_type: :single_select
  end

  if associated_record.is_a?(Referral)
    section "Referral" do
      form_field :referred_by_id, input_type: :single_select
    end
  end
end
```

`dynamic:` also takes a proc called with `(record, associated_record)`. When it returns `false`, the block runs once without a record (both arguments are `nil`), and only the sections marked `dynamic: true` run per record.

A dynamic form can hold `section`, `row` and `use_block`, but not `step`. Set the page title and description with the `new` options rather than `page_title` inside the block.

## Related

- [Form fields](../fields/form-fields.md): every `form_field` option
- [Nested form fields](./nested-form-fields.md)
- [Rows](./rows.md) and [Sections](./sections.md)
- [Edit page](./edit-page.md)
