---
title: Sections
sidebar_label: 🧱 Sections
description: Group fields into section blocks on show pages and forms, and nest sections inside sections with nested_form_section.
sidebar_position: 8
---

# Sections

`section` is a titled block of fields on a show page or form. Besides `field`, `form_field` and `nested_form_field`, a section can hold `row`s and `nested_form_section`s — a section inside another section.

## Quick example

```ruby
show page_title: :title do
  tab :profile, "" do
    section "User Details" do
      field :name
      field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR

      nested_form_section "Contact" do
        field :email
        field :phone
      end
    end
  end
end
```

## `section`

### Options

```ruby
section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, dynamic_fields: nil, &block)
```

| Name             | Type      | Default | Description                                          |
| ---------------- | --------- | ------- | ---------------------------------------------------- |
| `section_name`   | `String`  | required | Section title (`""` for none).                      |
| `display_if`     | `Proc`    | `nil`   | Lambda receiving the record; return `false` to hide. |
| `col_size`       | `Integer` | `nil`   | Width in the 12-column grid.                         |
| `html_attrs`     | `Hash`    | `nil`   | HTML attributes for the section element.             |
| `partial`        | `String`  | `nil`   | Render this partial as the section content.          |
| `dynamic_fields` | `Proc`    | `nil`   | Lambda evaluated per record that declares the section's fields. See below. |

```ruby
section("Basic Information", display_if: ->(current_object) { current_object.name == "John" }, col_size: 6, html_attrs: { class: "section-class" }) do
  field :title
end
```

`show_section` is deprecated: it is an alias of `section` without `col_size`. Use `section`.

### Recipes

#### Render a partial as the section content

```ruby
section "Preview", partial: "/catalyst/blog_post/preview"
```

On a form, the partial's inputs are saved only if they are declared. See [Which params are saved](../fields/form-fields.md#which-params-are-saved).

#### Dynamic fields

`dynamic_fields` takes a lambda that runs per record and declares the section's fields by calling `field`, `form_field` and the other section methods. Use it when the field list depends on the record itself, instead of writing many `display_if`s. The lambda receives `(record, associated_record)` — the second argument is the record selected in a nested context.

**Fields that depend on the record.** A settings page where the input type comes from the setting's own definition:

```ruby
edit page_title: "Edit Setting" do
  section "Setting Details", dynamic_fields: ->(record, _assoc) {
    setting = Catalyst::PlatformSetting::DEFAULT_SETTINGS.find { |s| s[:name] == record.name }
    input_type = setting&.dig(:input_type) || :text

    form_field :description, input_type: :text
    field_options = {input_type:}
    if %i[single_select multi_select].include?(input_type)
      field_options[:helper_method] = :ct_platform_setting_value_options
    end
    form_field :value, **field_options
  }
end
```

**Fields that depend on an associated record.** A form where picking a job in a nested context loads that job's questions:

```ruby
new do
  section "Job", dynamic_fields: ->(job_application, job) {
    job_application.job ||= job if job.is_a?(Job)
    job_application.build_answers_for_questions

    if job_application.job.present?
      form_field :job_id, input_type: :hidden, is_required: true
    else
      form_field :job_id, input_type: :single_select, helper_method: :select_options_for_open_job,
        helper_text: "Select a job to load its questions"
    end
    form_field :job_title, input_type: :string, disabled: ->(_) { true },
      display_if: ->(obj) { obj.job.present? }
  }
end
```

`dynamic_fields` also works on show pages — the lambda is evaluated per record before the section renders.

#### Hide a section conditionally

```ruby
section "Status Change Log", display_if: ->(record) { record.status_changes.any? } do
  field :approved_by_name
end
```

## `nested_form_section`

A section nested inside a `section`. On forms it renders a titled sub-group inside the parent section instead of a separate card; on show pages it renders a nested card inside the parent section's card. It holds the same things a `section` does — `field`, `form_field`, `nested_form_field` and `row` — and takes the same options except `dynamic_fields`.

### Options

```ruby
nested_form_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, &block)
```

| Name           | Type      | Default  | Description                                          |
| -------------- | --------- | -------- | ---------------------------------------------------- |
| `section_name` | `String`  | required | Sub-heading shown inside the parent section.         |
| `display_if`   | `Proc`    | `nil`    | Lambda receiving the record; return `false` to hide. |
| `col_size`     | `Integer` | `nil`    | Width in the 12-column grid.                         |
| `html_attrs`   | `Hash`    | `nil`    | HTML attributes for the nested section element.      |
| `partial`      | `String`  | `nil`    | Render this partial as the nested section's content. |

### Recipes

#### Group fields inside a form section

```ruby
new page_title: "Add User" do
  section "User Details" do
    form_field :name, input_type: :string
    form_field :status, input_type: :single_select, helper_method: :select_options_for_user_status

    nested_form_section "Contact" do
      form_field :email, input_type: :email
      form_field :phone, input_type: :phone
    end
  end
end
```

The form fields under "Contact" render grouped under their own sub-heading, inside the "User Details" section.

#### Group fields on a show page

```ruby
show page_title: :name do
  tab :profile, "" do
    section "User Details" do
      field :name
      field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR

      nested_form_section "Contact" do
        field :email
        field :phone
      end
    end
  end
end
```

#### Hold a nested form field

```ruby
new page_title: "Add Job" do
  section "Job" do
    form_field :title, input_type: :string

    nested_form_section "Questions" do
      nested_form_field :job_questions, submit_text: "+ Add Question" do
        form_field :question, input_type: :string
        form_field :is_required, input_type: :switch
      end
    end
  end
end
```

`nested_form_field` needs `accepts_nested_attributes_for` on the model — see [Nested form fields](./nested-form-fields.md).

## Related

- [Rows](./rows.md): lay sections out side by side
- [Show/hide sections and fields conditionally](../fields/conditional-fields.md)
- [Nested form fields](./nested-form-fields.md)
- [Alerts](../actions/alerts.md): `alert_box` inside sections
