---
title: Form Fields
sidebar_label: 📝 Form Fields
description: Every input type and option of form_field on new and edit forms.
sidebar_position: 3
---

# Form Fields

`form_field` adds an input inside a [`section`](../views/sections.md#section) of a [new](../views/new-page.md) or [edit](../views/edit-page.md) form.

## Quick example

```ruby
section "Details" do
  form_field :title, input_type: :string
  form_field :status, input_type: :single_select, collection: ["draft", "published", "archived"]
  form_field :published_at, input_type: :date
  form_field :body, input_type: :rich_text
end
```

## Options

```ruby
form_field(field_name, input_type = :string, attributes = {})
```

| Name                    | Type                       | Description                                                                                                                                                                                                                                                                                                                                                                                                   |
| ----------------------- | -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `field_name`            | `Symbol`                   | The name of the field (usually a model attribute).                                                                                                                                                                                                                                                                                                                                                            |
| `input_type`            | `Symbol`                   | The input type. Can be `:integer`, `:decimal`, `:string`, `:single_select`, `:multi_select`, `:date`, `:datetime`, `:text`, `:phone`, `:switch`, `:custom_single_select`, `:checkbox_group`, `:single_file_upload`, `:multi_file_upload`, `:hidden`, `:rich_text`, `:check_box`, `:radio_button`, `:custom_string`, `:custom_date`, `:radio_button_group`, `:color_picker`, or `:email`, or `:table_select`. Default: `:string`. |
| `label`                 | `String`                   | Custom label for the field. Defaults to titleized field name.                                                                                                                                                                                                                                                                                                                                                 |
| `collection`            | `Array`                    | Collection of options for select fields. For `:table_select`, the records to pick from.                                                                                                                                                                                                                                                                                                      |
| `disabled`              | `Proc`                     | Lambda that takes the current object and returns boolean to disable the field. Default: `->(_arg) { false }`.                                                                                                                                                                                                                                                                                                 |
| `helper_method`         | `Symbol`                   | Custom helper method defined in `custom_helper.rb` to provide collection or custom rendering.                                                                                                                                                                                                                                                                                                                 |
| `placeholder`           | `String`                   | Placeholder text for the input. Defaults to "Enter \{field\}" or "Select \{field\}" based on input type.                                                                                                                                                                                                                                                                                                      |
| `display_if`            | `Proc`                     | Lambda that takes the current object and returns boolean to conditionally display the field. Default: `->(_arg) { true }`.                                                                                                                                                                                                                                                                                    |
| `html_attrs`            | `Hash`                     | HTML attributes for the input element. Default: `{}`.                                                                                                                                                                                                                                                                                                                                                         |
| `col_size`              | `Integer`                  | Column size in grid layout.                                                                                                                                                                                                                                                                                                                                                                                   |
| `fetch_config`          | `Hash`, `Proc`             | Fetch `:single_select`/`:multi_select`/`:table_select` options remotely from a model scope as the user types. See [Remote options](./select-options.md#remote-options).                                                                                                                                                                                                                                                       |
| `helper_text`           | `String`                   | Helper text displayed below the input field.                                                                                                                                                                                                                                                                                                                                                                  |
| `image_preview`         | `Boolean`                  | Show image preview for file upload fields. Default: `false`.                                                                                                                                                                                                                                                                                                                                                  |
| `can_create_new_entity` | `Boolean`                  | Allow creating a new entity from select fields via a drawer form. Default: `false`.                                                                                                                                                                                                                                                                                                                           |
| `is_required`           | `Boolean`                  | Mark field as required. If omitted, the field is automatically marked required when the model has a `presence` validator for it, or when the field is a non-optional `belongs_to` foreign key. Default: `false` when no automatic condition is met.                                                                                                                                                           |
| `default_value`         | `Proc`, `String`, `Symbol` | Default value for the field, can be a string, symbol or a proc. proc takes an argument and returns a value. symbol will be called as a method from `custom_helper.rb`.                                                                                                                                                                                                                                        |
| `timezone`              | `String`, `Symbol`, `Proc` | Timezone to use when displaying and submitting `:datetime` fields. A `String` is used as a timezone name (e.g. `'Asia/Kolkata'`), a `Symbol` calls a helper method from `custom_helper.rb` with `(record, field_name)`, and a `Proc` receives the record and returns the timezone string.                                                                                                                    |
| `label_link`            | `Hash`                     | Renders a link next to the field label. Accepts `:url` (required), `:text` (default: `'Download'`), `:icon` (CSS icon class), and `:html_attrs` (extra HTML attributes for the link). The link opens in a new tab by default and downloads the file at `:url`.                                                                                                                                                |
| `value_method`          | `Symbol`                   | For `:table_select`: the attribute submitted for each selected row. Default: the primary key for `_id`/`_ids` fields, otherwise the first `column`. |
| `&block`                | `Block`                    | For `:table_select`: `column` calls listing the columns to show. Defaults to the index columns of the records' catalyst model. |

### Required fields

Catalyst automatically marks a form field as required when:

- the model declares `validates :field_name, presence: true`
- the field is a non-optional `belongs_to` foreign key (for example, `user_id` for `belongs_to :user`)

You can still explicitly mark a field as required using `is_required: true`, even when the model has no presence validator. The same logic applies to nested form fields based on the associated model.

## Recipes

### Basic form fields

```ruby
form_field :title, input_type: :string
form_field :description, input_type: :text
form_field :email, input_type: :email
```

### Select fields

```ruby
form_field :status, input_type: :single_select, collection: ['draft', 'published', 'archived']
form_field :category_id, input_type: :single_select, helper_method: :category_collection
form_field :tag_ids, input_type: :multi_select, helper_method: :tag_collection
form_field :category_id, input_type: :single_select, helper_method: :category_collection,
  can_create_new_entity: true    # "create new" drawer inside the select
```

### Table select

`:table_select` shows the options as a table and lets the user pick rows. Unlike the other
select inputs, `collection` or `helper_method` returns the records themselves. The table shows
the index columns of the records' own catalyst model:

```ruby
form_field :tag_ids, input_type: :table_select, helper_method: :tags_for_table
```

To show other columns, or when the records have no catalyst model, list them in a block.
`column` takes the same options as on the index page.

```ruby
form_field :tag_ids, input_type: :table_select, helper_method: :tags_for_table do
  column :name, header: "Tag"
  column :status, field_type: :badge
end
```

The first `column` is the label. It is also the submitted value for fields that are not
associations, so `owner_code` below submits each owner's code. `value_method` overrides that.
Rows are always picked with checkboxes — multiple selection is the only mode:

```ruby
form_field :owner_code, input_type: :table_select, helper_method: :owners_for_table do
  column :code, header: "Code"
  column :name, header: "Owner"
end
```

Every record is rendered, so keep the collection small. MCP tools see the records as
`label`/`value` options, labelled by the first column.

A `fetch_config` — the same config selects and filters use — fetches the records remotely
from a model scope instead of a collection. The table loads into a Turbo Frame from the
signed `fetch_options` endpoint and looks like the index table: the same search box above it,
the same pagination bar (with the per-page menu) below it. It reloads when you search or a
`dependent_fields` input changes, and rows picked on other pages stay selected:

```ruby
form_field :tag_ids, input_type: :table_select,
                     fetch_config: { model: "Tag", scope_name: "catalyst_search" }
```

Columns and `value_method` default from the configured model's index fields; the scope must
accept a `search:` keyword argument, plus one keyword per `dependent_fields` entry. Columns
from a block are signed into the endpoint URL, so only their plain options carry over
(`header`, `field_type`, `badge_class`, `format`, `prefix`, `suffix`, `precision`); lambdas
such as `display_if` are dropped.

### Radio buttons and checkboxes

```ruby
form_field :preference, input_type: :radio_button_group,
  collection: [["Option A", "option_a"], ["Option B", "option_b"]]
form_field :role_ids, input_type: :checkbox_group, helper_method: :role_collection
form_field :terms_accepted, input_type: :check_box
```

### Switch and hidden fields

```ruby
form_field :is_featured, input_type: :switch, label: "Featured?"
form_field :job_id, input_type: :hidden     # submitted but never rendered
```

### Date and datetime fields

```ruby
form_field :published_at, input_type: :date
form_field :event_time, input_type: :datetime
form_field :event_time, input_type: :datetime, timezone: 'Asia/Kolkata'
form_field :event_time, input_type: :datetime, timezone: ->(record) { record.user.timezone }
form_field :event_time, input_type: :datetime, timezone: :record_timezone  # calls record_timezone(record, field_name) in custom_helper.rb
```

### File upload fields

```ruby
form_field :avatar, input_type: :single_file_upload, image_preview: true
form_field :documents, input_type: :multi_file_upload
```

#### S3 CORS for direct uploads

When the host app has Active Storage's direct-upload route (`rails_direct_uploads_url`, added by Active Storage by default), file upload fields upload from the browser straight to the storage bucket instead of through the app. The bucket must allow the app's domain through a CORS rule. Without it the browser blocks the request: the file may still reach the bucket, but the field reports **Failed** or a validation error and the record is not saved.

Add the rule once per bucket, for every environment (staging, production, …):

1. Open the [S3 console](https://console.aws.amazon.com/s3/) and choose the bucket the app stores files in (the `bucket:` of the S3 service in `config/storage.yml`).
2. Open the **Permissions** tab and scroll to **Cross-origin resource sharing (CORS)**.
3. Click **Edit**, paste the configuration below, replace the example origins with the domains the admin panel is served from, and click **Save changes**.

```json
[
  {
    "AllowedOrigins": [
      "https://admin.example.com",
      "https://staging-admin.example.com"
    ],
    "AllowedMethods": ["GET", "HEAD", "PUT", "POST"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag"],
    "MaxAgeSeconds": 3600
  }
]
```

| Key              | What to set                                                                                                                                                   |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `AllowedOrigins` | Every origin that renders the form: scheme and host, plus port if it isn't the default, with no trailing slash. Add `http://localhost:3000` only for a bucket used in development. |
| `AllowedMethods` | `PUT` is the upload itself; `GET` and `HEAD` let previews and downloads load in the browser. Keep `POST` for S3-compatible services that use it.               |
| `AllowedHeaders` | `*`, because the upload sends `Content-Type`, `Content-MD5` and `Content-Disposition` headers that are signed into the URL.                                |
| `ExposeHeaders`  | `ETag`, so the browser can read the upload response.                                                                                                          |
| `MaxAgeSeconds`  | How long browsers cache the preflight check. Any value works; `3600` is one hour.                                                                             |

If the bucket already has CORS rules, add this object to the existing array instead of replacing it. To apply the same rule from the command line, save the array as `{"CORSRules": [...]}` in `cors.json` and run:

```sh
aws s3api put-bucket-cors --bucket <bucket-name> --cors-configuration file://cors.json
```

`put-bucket-cors` replaces every existing rule on the bucket, so include any rules you want to keep. S3-compatible services such as Tigris and Cloudflare R2 accept the same configuration.

### Field with conditional display

```ruby
form_field :admin_notes, input_type: :text, display_if: ->(record) { current_user.admin? }
```

### Disabled field

A field the user can see but not change — the lambda receives the record:

```ruby
form_field :job_title, input_type: :string, disabled: ->(_) { true }, label: "Job"
form_field :name, input_type: :string, disabled: ->(record) { record.is_featured? }
```

Pair `disabled` with `helper_text` to explain why the field is locked.

### Two fields per row

`col_size` puts fields side by side in the 12-column grid:

```ruby
section "Duration" do
  form_field :start_date, input_type: :date, col_size: 6
  form_field :end_date, input_type: :date, col_size: 6
end
```

### Remote options

`fetch_config` queries a model scope for options instead of rendering them in the page — see [Select options](./select-options.md#remote-options):

```ruby
form_field :city_id, input_type: :single_select,
                     fetch_config: { model: "City", scope_name: "catalyst_search" }
```

### Date constraints via HTML attributes

`html_attrs` lands on the input element, so Stimulus/data attributes work:

```ruby
form_field :published_at, input_type: :date, label: "Publish Date",
  helper_text: "Today or a past date only.",
  html_attrs: { data: { max_date: "today" } }
```

### Field with helper text and required

```ruby
form_field :password, input_type: :string, helper_text: 'Minimum 8 characters', is_required: true
```

### Field with HTML attributes

```ruby
form_field :bio, input_type: :text, html_attrs: { 'data-custom' => 'value' }
```

### Rich text and color picker

```ruby
form_field :content, input_type: :rich_text
form_field :theme_color, input_type: :color_picker
```

### Field with default value

```ruby
form_field :name, input_type: :string, default_value: 'draft'
form_field :name, input_type: :string, default_value: :user_name
form_field :name, input_type: :string, default_value: ->(record) { record.name }
```

### Field with a label link

```ruby
form_field :resume, input_type: :single_file_upload,
                     label_link: { url: 'https://example.com/resume-template.docx', text: 'Download Template', icon: 'fa fa-download' }
```

## Related

- [Select options](./select-options.md)
- [Show/hide fields conditionally](./conditional-fields.md)
- [Nested form fields](../views/nested-form-fields.md)
