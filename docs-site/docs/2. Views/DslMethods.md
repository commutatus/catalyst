# Module: `DSL Methods`

Defined in `lib/cm_admin/models/dsl_method.rb`

## Instance Method Summary

| Method                                                | Description                                                   |
| ----------------------------------------------------- | ------------------------------------------------------------- |
| [`action_group`](#action_group)                       | Create a new group for actions.                               |
| [`alert_box`](#alert_box)                             | Adds a new alert to the current section.                      |
| [`all_db_columns`](#all_db_columns)                   | Get all DB columns for index layout automatically.            |
| [`bulk_action`](#bulk_action)                         | Define a bulk action for selected records.                    |
| [`cm_edit`](#cm_edit)                                 | Create the edit form page.                                    |
| [`cm_index`](#cm_index)                               | Create index/list page with pagination.                       |
| [`cm_new`](#cm_new)                                   | Create the “new/create” form page.                            |
| [`cm_destroy`](#cm_destroy)                           | Create the “destroy” form page.                               |
| [`cm_section`](#cm_section)                           | Define a layout section for forms/pages.                      |
| [`cm_show`](#cm_show)                                 | Create the detail/show page.                                  |
| [`cm_show_section`](#cm_show_section-deprecated)      | **⚠️ Deprecated** — use `cm_section` instead.                 |
| [`cm_dashboard`](#cm_dashboard)                       | Create the dashboard page with widgets, filters, and widgets. |
| [`column`](#column)                                   | Create a new column for index layout.                         |
| [`custom_action`](#custom_action)                     | Define a custom action beyond CRUD.                           |
| [`eager_load_associations`](#eager_load_associations) | Preload associations to avoid N+1 queries.                    |
| [`relationship_type`](#tab)                           | Specify `has_many` or `has_one` relationship for a tab.       |
| [`field`](#field)                                     | Add a field to the show page.                                 |
| [`filter`](#filter)                                   | Add filters to index/list page.                               |
| [`form_field`](#form_field)                           | Add a field to the new or edit form.                          |
| [`title_icon`](#title_icon)                           | Add an icon button with link and tooltip next to the title.   |
| [`kanban_view`](#kanban_view)                         | Show index page as Kanban board view.                         |
| [`page_description`](#page_description)               | Set page description.                                         |
| [`page_title`](#page_title)                           | Set page title.                                               |
| [`row`](#row)                                         | Add a row wrapper for layout.                                 |
| [`scope_list`](#scope_list)                           | Add scopes for index action.                                  |
| [`sort`](#sort)                                       | Configure sortable columns (preferred alternative).           |
| [`tab`](#tab)                                         | Add tabs on show page, usually for associations.              |

## `cm_index`

Create a table view for the index page with pagination.

### Parameters

| Name               | Type     | Description                                                                              |
| ------------------ | -------- | ---------------------------------------------------------------------------------------- |
| `display_name`     | `String` | The display name of the page.                                                            |
| `page_title`       | `String` | The title of the page. If not provided, defaults to the formatted model name pluralized. |
| `page_description` | `String` | The description of the page.                                                             |
| `partial`          | `String` | The partial path to render for the page.                                                 |
| `view_type`        | `Symbol` | The type of index view. Allowed values: `:table`, `:card`, `:kanban`. Default: `:table`. |

---

### Example — Basic index page

```ruby
cm_index do
  page_title 'Post'
  column :title
  column :created_at, field_type: :date, format: '%d %b, %Y'
  column :updated_at, field_type: :date, format: '%d %b, %Y', header: 'Last Updated At'
end
```

---

### Display Types Supported

| View Type | Usage                                            |
| --------- | ------------------------------------------------ |
| `:table`  | Default table layout with pagination.            |
| `:card`   | Card-style layout (good for media-rich models).  |
| `:kanban` | Kanban-style board grouped by a status or field. |

---

### Notes

- `cm_index` must wrap all columns and filters meant for the index view.
- If no `page_title` is given, it automatically becomes the pluralized resource name.
- To build a Kanban index, use `view_type: :kanban` together with a `kanban_view` declaration.

---

### Method Signature

```ruby
cm_index(display_name: nil, page_title: nil, page_description: nil, partial: nil, view_type: :table)
```

## `cm_show`

Create a view for the show page.

### Parameters

| Name               | Type               | Description                                                                          |
| ------------------ | ------------------ | ------------------------------------------------------------------------------------ |
| `display_name`     | `String`           | The display name of the page.                                                        |
| `page_title`       | `String \| Symbol` | The title of the page. If a symbol is passed, it will be a method name on the model. |
| `page_description` | `String`           | The description of the page.                                                         |
| `partial`          | `String`           | The partial path to render for the page.                                             |

### Example — Showing page

```ruby
cm_show page_title: :title do
  tab :profile, '' do
    cm_section 'Post Details' do
      field :title
      field :body, field_type: :rich_text
      field :is_featured
      field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
    end
  end
end
```

### Method Signature

```ruby
cm_show(display_name: nil, page_title: nil, page_description: nil, partial: nil)
```

---

## `cm_edit`

Create a form for the edit action.

### Parameters

| Name               | Type               | Description                                            |
| ------------------ | ------------------ | ------------------------------------------------------ |
| `display_name`     | `String`           | The display/button name of the page.                   |
| `page_title`       | `String \| Symbol` | The title of the page, symbol will use a model method. |
| `page_description` | `String`           | Description of the page.                               |
| `partial`          | `String`           | Partial path of the page.                              |
| `redirect_to`      | `Proc, nil`        | Lambda to redirect after update.                       |
| `display_if`       | `Proc`             | Lambda to conditionally display the form.              |

### Example — Editing page with redirect

```ruby
cm_edit(display_name: 'Edit Post', page_title: "Edit Post", page_description: 'Enter all details to edit Post', redirect_to: ->(current_object) { "/pages/#{current_object.id}" }) do
  cm_section 'Details' do
    form_field :title, input_type: :string
    form_field :body, input_type: :rich_text
  end
end
```

### Method Signature

```ruby
cm_edit(display_name: 'Edit', page_title: nil, page_description: nil, partial: nil, redirect_to: nil, display_if: ->(_arg) { true })
```

---

## `cm_new`

Create a form for the new action.

### Parameters

| Name                  | Type        | Description                                        |
| --------------------- | ----------- | -------------------------------------------------- |
| `display_name`        | `String`    | The display/button name of the page.               |
| `page_title`          | `String`    | The title of the page.                             |
| `page_description`    | `String`    | Description of the page.                           |
| `partial`             | `String`    | Partial path of the page.                          |
| `redirect_to`         | `Proc, nil` | Lambda to redirect after create.                   |
| `allow_create_action` | `Proc`      | Lambda to control whether the Add button is shown. |

### Example — Creating a new page with redirect

```ruby
cm_new(display_name: 'Add Post', page_title: "Add Post", page_description: 'Enter all details to add Post', redirect_to: ->(current_object) { "/pages/#{current_object.id}" }) do
  cm_section 'Details' do
    form_field :title, input_type: :string
    form_field :body, input_type: :rich_text
  end
end
```

### Method Signature

```ruby
cm_new(display_name: 'Add', page_title: nil, page_description: nil, partial: nil, redirect_to: nil, allow_create_action: -> { true })
```

---

## `cm_destroy`

Create a form for the destroy action.

### Parameters

| Name                | Type               | Description                                            |
| ------------------- | ------------------ | ------------------------------------------------------ |
| `display_name`      | `String`           | The display/button name of the page.                   |
| `page_title`        | `String \| Symbol` | The title of the page, symbol will use a model method. |
| `page_description`  | `String`           | Description of the page.                               |
| `confirmation_text` | `String`           | Confirmation text to show in the modal.                |
| `partial`           | `String`           | Partial path of the page.                              |
| `redirect_to`       | `Proc, nil`        | Lambda to redirect after destroy.                      |
| `display_if`        | `Proc`             | Lambda to conditionally display the form.              |

### Example — Destroying page with redirect

```ruby
cm_destroy(display_name: 'Delete Post', page_title: "Delete Post", page_description: 'Are you sure you want to delete this Post?', confirmation_text: 'Delete', redirect_to: ->(current_object) { "/pages" })
```

### Method Signature

```ruby
cm_destroy(display_name: 'Delete', page_title: nil, page_description: nil, partial: nil, redirect_to: nil, confirmation_text: 'Delete', display_if: ->(_arg) { true })
```

---

## `page_title`

Set page title for the current action.

| Name    | Type     | Description        |
| ------- | -------- | ------------------ |
| `title` | `String` | Title of the page. |

### Method Signature

```ruby
page_title(title)
```

---

## `page_description`

Set page description for the current action. Rendered below the page title in the header on every action that displays the top navbar.

The description supports rich text (HTML) — text formatting, lists and hyperlinks are allowed. Media elements (images, videos, iframes) are stripped by sanitization. Links open in a new tab automatically. Long descriptions are truncated to two lines with a **View more / View less** toggle.

| Name          | Type     | Description                             |
| ------------- | -------- | --------------------------------------- |
| `description` | `String` | Description of the page (HTML allowed). |

### Method Signature

```ruby
page_description(description)
```

### Example

```ruby
cm_index do
  page_description '<p>This is an optional rich text field and its content is truncated after two lines to keep the layout clean and concise.</p><ul><li><strong>Key highlight:</strong> Lorem ipsum dolor sit amet.</li></ul>'
end
```

---

## `title_icon`

Configure an optional icon button rendered next to the page title in the header. The icon links to a URL (e.g. a video or document) and shows a tooltip on hover. The button renders only when both `icon_name` and `url` are provided.

| Name         | Type     | Description                                                 |
| ------------ | -------- | ----------------------------------------------------------- |
| `icon_name`  | `String` | Icon class for the button (e.g. `fa-solid fa-circle-info`). |
| `url`        | `String` | URL the icon button links to (opens in a new tab).          |
| `tooltip`    | `String` | Optional tooltip text describing the button's purpose.      |
| `display_if` | `Proc`   | Optional lambda controlling the button's visibility.        |

### Method Signature

```ruby
title_icon(icon_name: nil, url: nil, tooltip: nil, display_if: nil)
```

### Example

```ruby
cm_index do
  title_icon icon_name: 'fa-solid fa-circle-info', url: 'https://example.com/tutorial', tooltip: 'Click to view tutorial'
end
```

---

## `kanban_view`

Set Kanban view for the current action.

| Name          | Type     | Description                |
| ------------- | -------- | -------------------------- |
| `column_name` | `String` | Name of the Kanban column. |
| `exclude`     | `Array`  | Fields to exclude.         |
| `only`        | `Array`  | Fields to include.         |

### Method Signature

```ruby
kanban_view(column_name, exclude: [], only: [])
```

---

## `scope_list`

Set scopes for the current action.

| Name     | Type    | Description      |
| -------- | ------- | ---------------- |
| `scopes` | `Array` | Array of scopes. |

### Method Signature

```ruby
scope_list(scopes = [])
```

---

## `tab`

Create a new tab on the show page.

### Parameters

| Name                      | Type               | Description                                                                          |
| ------------------------- | ------------------ | ------------------------------------------------------------------------------------ |
| `tab_name`                | `String \| Symbol` | Name of the tab.                                                                     |
| `action_name`             | `String`           | Name of the action.                                                                  |
| `associated_model`        | `String`           | Associated model name.                                                               |
| `layout_type`             | `String`           | Layout type: `cm_association_index` or `cm_association_show`.                        |
| `layout`                  | `String`           | Layout of the tab.                                                                   |
| `partial`                 | `String`           | Partial path of the tab.                                                             |
| `display_if`              | `Proc`             | Lambda returning boolean to display tab.                                             |
| `view_type`               | `Symbol`           | View type: `:table` or `:card`.                                                      |
| `show_count`              | `Boolean`          | Whether to show record count. Default: `true`.                                       |
| `associated_model_name`   | `String`           | Name of associated model if different from class name.                               |
| `allow_create_action`     | `Proc`             | Lambda to control whether the Add button is shown.                                   |
| `eager_load_associations` | `Array`            | Associations to eager load to avoid N+1 queries.                                     |
| `relationship_type`       | `Symbol`           | Type of relationship. Allowed values: `:has_many`, `:has_one`. Default: `:has_many`. |

### Example — Tab with `has_many` relationship

```ruby
tab :comments, 'comment', associated_model: 'comments', layout_type: 'cm_association_index', show_count: true do
  column :message
end
```

### Example — Tab with `has_one` relationship

```ruby
tab :profile, 'profile', associated_model: 'profile', layout_type: 'cm_association_show',
    relationship_type: :has_one, show_count: false
```

### Method Signature

```ruby
tab(tab_name, action_name, associated_model: nil, layout_type: nil, layout: nil, partial: nil, display_if: nil, show_count: true, view_type: nil, associated_model_name: nil, allow_create_action: -> { true }, eager_load_associations: nil, relationship_type: :has_many, &block)
```

### Configuration

After creating a tab, make sure to update the permissions for the respective role in the Permissions tab.

---

## `row`

Create a new row on a page or form.

| Name         | Type   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `display_if` | `Proc` | Lambda returning boolean to display row. |
| `html_attrs` | `Hash` | HTML attributes for the row.             |

### Example — Conditional Row with Section

```ruby
row(display_if: ->(current_object) { current_object.name == 'John' }, html_attrs: { class: 'row-class' }) do
  cm_section 'Details' do
    form_field :title, input_type: :string
  end
end
```

### Method Signature

```ruby
row(display_if: nil, html_attrs: nil, &block)
```

---

## `cm_section`

Create a new section on a page or form.

| Name             | Type      | Description                                  |
| ---------------- | --------- | -------------------------------------------- |
| `section_name`   | `String`  | Name of section.                             |
| `display_if`     | `Proc`    | Lambda returning boolean to display section. |
| `col_size`       | `Integer` | Column size in grid layout.                  |
| `html_attrs`     | `Hash`    | HTML attributes for the section.             |
| `partial`        | `String`  | Partial path.                                |
| `dynamic_fields` | Any       | Dynamic fields.                              |

### Example: Creating a section

```ruby
cm_section('Basic Information', display_if: ->(current_object) { current_object.name == 'John' }, col_size: 6, html_attrs: { class: 'section-class' }) do
  field :title, input_type: :string
end
```

### Method Signature

```ruby
cm_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, dynamic_fields: nil, &block)
```

---

## `cm_show_section` **(Deprecated)**

Use `cm_section` instead.

---

## `cm_dashboard`

Create a dashboard page with widgets, filters, and sortable columns.

### Parameters

| Name               | Type                | Description                                                                                                                                  |
| ------------------ | ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`             | `Symbol`            | The unique name of the dashboard action.                                                                                                     |
| `display_name`     | `String`            | The display name of the page.                                                                                                                |
| `icon_name`        | `String`            | The icon name for the dashboard link.                                                                                                        |
| `page_title`       | `String`            | The title of the page.                                                                                                                       |
| `page_description` | `String`            | The description of the page.                                                                                                                 |
| `partial`          | `String`            | The partial path to render for the page.                                                                                                     |
| `show_on_index`    | `Boolean`, `Symbol` | Adds a button for this dashboard to the index page's top bar: `true` or `:right`, `:left` or `:center` to choose where. Defaults to `false`. |

### Example — Single dashboard page

```ruby
cm_dashboard :my_dashboard, display_name: 'User Dashboard' do
  page_title 'User Dashboard'
  filter %i[email first_name], :search, placeholder: 'Search'

  sort column: 'updated_at', display_name: 'Last Updated At'
  sort column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc'

  row do
    cm_section 'Charts' do
      chart :chart_data, chart_type: :pie_chart
    end
  end
end
```

### Example — A dashboard button on the index page

```ruby
cm_dashboard :dashboard_user, display_name: 'Dashboard', icon_name: 'fa-solid fa-chart-line', show_on_index: :center do
  # ... dashboard configuration
end
```

Where the button sits depends on the value:

| Value              | Position                                                       |
| ------------------ | -------------------------------------------------------------- |
| `true` or `:right` | At the right, before the other actions such as Import and Add. |
| `:left`            | At the left, under the page title.                             |
| `:center`          | In the middle of the bar, between the title and the actions.   |

Any other value raises an `ArgumentError`. The button is labelled with `display_name` (the dashboard's
name, titleized, when none is given) and uses `icon_name` (a chart icon when none is given). On small screens
all three positions move into the actions menu. Users who are not allowed to open the dashboard do not see it, and dashboards
declared without `show_on_index:` are reachable only from the sidebar, as before. (`show_on_index` is the same
option custom actions use to appear on the index page; for a dashboard it means the top bar.)

### Method Signature

```ruby
cm_dashboard(name, display_name: nil, icon_name: nil, page_title: nil, page_description: nil, partial: nil, show_on_index: false)
```

---

## `column`

Create a new column for index layout.

### Parameters

| Name                    | Type                       | Description                                                                                                                                                                                                                                                                                                   |
| ----------------------- | -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `field_name`            | `String`                   | The name of the field.                                                                                                                                                                                                                                                                                        |
| `field_type`            | `Symbol`                   | The type of field. Can be `:association`, `:attachment`, `:badge`, `:boolean`, `:color_picker`, `:custom`, `:date`, `:datetime`, `:decimal`, `:drawer`, `:enum`, `:image`, `:integer`, `:link`, `:link_to_email`, `:link_to_phone`, `:money`, `:money_with_symbol`, `:rich_text`, `:string`, or `:text`.      |
| `header`                | `String`                   | The header of the field.                                                                                                                                                                                                                                                                                      |
| `format`                | `String`                   | The format of the field for date fields.                                                                                                                                                                                                                                                                      |
| `prefix`                | `String`                   | Prefix to display before the field value.                                                                                                                                                                                                                                                                     |
| `suffix`                | `String`                   | Suffix to display after the field value.                                                                                                                                                                                                                                                                      |
| `exportable`            | `Boolean`                  | Whether the column is exportable. Default is `true`.                                                                                                                                                                                                                                                          |
| `round`                 | `Integer`                  | Number of decimal places to round numeric values to.                                                                                                                                                                                                                                                          |
| `height`                | `Integer`                  | The height of the field for image fields.                                                                                                                                                                                                                                                                     |
| `width`                 | `Integer`                  | The width of the field for image fields.                                                                                                                                                                                                                                                                      |
| `cm_css_class`          | `String`                   | CSS class to apply to the column.                                                                                                                                                                                                                                                                             |
| `link`                  | `Boolean`                  | Whether to render the field as a link.                                                                                                                                                                                                                                                                        |
| `url`                   | `String`                   | Custom URL for the link field.                                                                                                                                                                                                                                                                                |
| `link_text`             | `String`                   | Custom text to display for the link.                                                                                                                                                                                                                                                                          |
| `custom_method`         | `Symbol`                   | Custom method to call on the record for the field value.                                                                                                                                                                                                                                                      |
| `helper_method`         | `Symbol`                   | The helper method for the field. Should be defined in `custom_helper.rb` and will take two arguments: `record` and `field_name`.                                                                                                                                                                              |
| `export_method`         | `Symbol`                   | The export method for the field. Should be defined in the model and will take no arguments.                                                                                                                                                                                                                   |
| `managable`             | `Boolean`                  | Whether the column is managable (can be shown/hidden by the user). Default is `true`.                                                                                                                                                                                                                         |
| `lockable`              | `Boolean`                  | Whether the column is lockable (always visible). Default is `false`.                                                                                                                                                                                                                                          |
| `viewable`              | `Boolean`                  | Whether the column is visible when the table first loads. When `false`, the column is hidden by default but still listed under Hidden in the Manage Columns panel, so users can enable it; the choice persists with their column preferences. Default is `true`.                                              |
| `drawer_partial`        | `String`                   | Partial path for drawer field type.                                                                                                                                                                                                                                                                           |
| `badge_class`           | `Hash`                     | Badge classes for the field. Values must be `cm-badge-*` classes (see [Status Tags](../3.%20Features/status-tags.md)). Example: `{ approved: 'cm-badge-green', draft: 'cm-badge-yellow', rejected: 'cm-badge-red' }`.                                                                                         |
| `badge_helper_texts`    | `Hash`                     | Helper texts for badge fields, shown as a tooltip icon next to the badge. Example: `{ approved: 'Reviewed by admin', rejected: 'Check rejection reason' }`. Default: `{}`.                                                                                                                                    |
| `display_if`            | `Proc`                     | A lambda that takes the current object and returns true or false.                                                                                                                                                                                                                                             |
| `association_name`      | `Symbol`                   | Name of the association for `field_type: :association`.                                                                                                                                                                                                                                                       |
| `association_type`      | `Symbol`                   | Type of the association (`:belongs_to`, `:has_one`, `:has_many`).                                                                                                                                                                                                                                             |
| `add_to_filter`         | `Boolean`                  | Whether to add this column to filters. Default is `true`.                                                                                                                                                                                                                                                     |
| `card_image`            | `Boolean`                  | Whether this column is the card image for card/kanban view. Default is `false`.                                                                                                                                                                                                                               |
| `card_title`            | `Boolean`                  | Whether this column is the card title for card/kanban view. When no column is marked as the title, the first column is used as the title. Default is `false`.                                                                                                                                                 |
| `card_footer`           | `Boolean`                  | Whether this column is the card footer for card/kanban view. Default is `false`.                                                                                                                                                                                                                              |
| `no_wrap`               | `Boolean`                  | Whether to wrap the content of the field or not. Default is `false`.                                                                                                                                                                                                                                          |
| `display_as_local_time` | `Boolean`                  | Whether to display datetime fields in the user's local time using the `local_time` helper. When `false`, the datetime is formatted server-side using `strftime`. Default: `true`.                                                                                                                             |
| `timezone`              | `String`, `Symbol`, `Proc` | Timezone to use when displaying `:datetime` fields. A `String` is used as a timezone name (e.g. `'Asia/Kolkata'`), a `Symbol` calls a helper method from `custom_helper.rb` with `(record, field_name)`, and a `Proc` receives the record and returns the timezone string. Overrides `display_as_local_time`. |

### Example

```ruby
column('name', field_type: :string)
```

### Method Signature

```ruby
column(field_name, options = {})
```

---

## `all_db_columns`

Get all database columns for a model for index layout.

| Name      | Type   | Description             |
| --------- | ------ | ----------------------- |
| `options` | `Hash` | Options like `exclude`. |

### Example

```ruby
all_db_columns(exclude: ['id'])
```

### Method Signature

```ruby
all_db_columns(options = {})
```

---

## `action_group`

Create a new group for actions.

| Name         | Type     | Description         |
| ------------ | -------- | ------------------- |
| `name`       | `String` | Group name.         |
| `icon_name`  | `String` | FontAwesome icon.   |
| `icon_style` | `String` | CSS style for icon. |

### Example

```ruby
action_group 'Basic Information', icon_name: 'fa fa-list', icon_style: 'color: #000000' do
  custom_action 'Edit', verb: 'get', display_type: :button, icon_name: 'fa fa-edit', icon_style: 'color: #000000' do
    @posts = Post.all
  end
end
```

### Method Signature

```ruby
action_group(name, icon_name: 'fa fa-list', icon_style: nil)
```

---

## `custom_action`

Create a new custom action for model.

### Parameters

| Name                  | Type     | Description                                                                                                                          |
| --------------------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `name`                | `String` | The name of the action.                                                                                                              |
| `page_title`          | `String` | The title of the page.                                                                                                               |
| `page_description`    | `String` | The description of the page.                                                                                                         |
| `display_name`        | `String` | The display name of the action.                                                                                                      |
| `verb`                | `String` | The HTTP verb of the action. Can be `get`, `post`, `put`, `patch`, or `delete`.                                                      |
| `layout`              | `String` | The layout of the action.                                                                                                            |
| `layout_type`         | `String` | The layout type of the action. Can be `cm_association_index` or `cm_association_show`.                                               |
| `partial`             | `String` | The partial path of the action.                                                                                                      |
| `path`                | `String` | The path of the action.                                                                                                              |
| `display_type`        | `Symbol` | The display type of the action. Can be `:button`, `:modal`, `:form_modal`, `:form_page`, `:page`, or `:icon_only`.                   |
| `modal_configuration` | `Hash`   | The configuration of the modal.                                                                                                      |
| `url_params`          | `Hash`   | The URL parameters of the action.                                                                                                    |
| `display_if`          | `Proc`   | A lambda that takes the current object and returns true or false.                                                                    |
| `route_type`          | `String` | The route type of the action. Can be `member` or `collection`.                                                                       |
| `icon_name`           | `String` | The icon name of the action, following Font Awesome icon names.                                                                      |
| `icon_style`          | `String` | The icon style of the action, following Font Awesome style. Example: `"--fa-primary-color: #fecb3e; --fa-secondary-color: #e63b7a;"` |
| `group_name`          | `String` | The group name of the action. All actions with the same group name will be grouped together in a dropdown.                           |
| `alert_type`          | `Symbol` | The type of success alert to show. Choices are `:flash` and `:banner`. Only applies to success messages.                             |

### Configuration

After creating a custom action, make sure to update the permissions for the respective role in the Permissions tab.

### Examples

1. Creating a custom action with modal

```ruby
  custom_action name: 'approve', route_type: 'member', verb: 'patch', icon_name: 'fa-regular fa-circle-check', path: ':id/approve', display_type: :modal, display_if: lambda(&:draft?), modal_configuration: { title: 'Approve Post', description: 'Are you sure you want approve this post', confirmation_text: 'Approve' } do
    post = ::Post.find(params[:id])
    post.approved!
    post
  end
```

2. Creating a custom action with button

```ruby
  custom_action name: 'approve', route_type: 'member', verb: 'patch', icon_name: 'fa-regular fa-circle-check', path: ':id/approve', display_type: :button, display_if: lambda(&:draft?), group_name: 'my action' do
    post = ::Post.find(params[:id])
    post.approved!
    post
  end
```

3. Creating a custom action with form modal and form page

```ruby
custom_action name: 'assignee_update', display_name: 'Assignee', verb: 'post', route_type: 'member',
              icon_name: 'fa-regular fa-user', display_type: :form_modal, path: ':id/assignee_update',
              modal_configuration: { title: 'Select Assignees', confirmation_text: 'Submit' } do
  form do
    cm_section '' do
      alert_box body: "An email notification will be sent to each assignee once you confirm.",
                type: :info
      form_field :assignee_ids, input_type: :multi_select, helper_method: :select_options_for_active_employee,
                                label: 'Assignees'
    end
  end
  on_submit do
    @task = ::Task.find(params[:id])
    @task.update!(assignee_ids: params.dig(:task, :assignee_ids))
    @task
  end
end
```

### Method Signature

```ruby
custom_action(name: nil, page_title: nil, page_description: nil, display_name: nil, verb: nil, layout: nil, layout_type: nil, partial: nil, path: nil, display_type: nil, redirect_to: nil, modal_configuration: {}, url_params: {}, display_if: ->(_) { true }, route_type: nil, icon_name: 'fa fa-th-large', icon_style: nil, group_name: nil, success_message: ->(_) { nil }, error_message: ->(_, _) { nil }, alert_type: :flash, &block)
```

---

## `bulk_action`

Create a new bulk action for a model.

### Parameters

| Name                  | Type     | Description                                                                                                       |
| --------------------- | -------- | ----------------------------------------------------------------------------------------------------------------- |
| `name`                | `String` | The name of the action.                                                                                           |
| `display_name`        | `String` | The display name of the action.                                                                                   |
| `display_if`          | `Proc`   | A lambda that takes the current object and returns true or false.                                                 |
| `redirection_url`     | `String` | The redirection URL of the action.                                                                                |
| `icon_name`           | `String` | The icon name of the action, following Font Awesome icon names.                                                   |
| `verb`                | `String` | The HTTP verb of the action. Can be `get`, `post`, `put`, `patch`, or `delete`.                                   |
| `display_type`        | `Symbol` | The display type of the action. Can be `:page`, `:modal`, `:form_modal`, `:button`, or `:icon_only` (deprecated). |
| `modal_configuration` | `Hash`   | The configuration of the modal.                                                                                   |
| `route_type`          | `String` | The route type of the action. Can be `member` or `collection`.                                                    |
| `partial`             | `String` | The partial path of the action.                                                                                   |
| `execution_mode`      | `Symbol` | The execution mode of the action. Can be `:bulk` or `:individual` (default `:individual`).                        |
| `alert_type`          | `Symbol` | The type of success alert to show. Choices are `:flash` and `:banner`. Only applies to success messages.          |

- Supports `:individual` or `:bulk` execution mode and `form_modal` for custom forms.

### Examples

1. Creating a bulk action

```ruby
  bulk_action name: 'approve', display_name: 'Approve', display_if: lambda { |arg| arg.draft? }, redirection_url: '/posts', icon_name: 'fa-regular fa-circle-check', verb: :patch, display_type: :modal, modal_configuration: { title: 'Approve Post', description: 'Are you sure you want approve this post', confirmation_text: 'Approve' }, execution_mode: :individual do
    posts = ::Post.where(id: params[:ids])
    posts.each(&:approved!)
    posts
  end
```

2. Creating a bulk action with form

```ruby
bulk_action name: 'bulk_status_update', display_name: 'Status',
            icon_name: 'fa-light fa-arrow-progress', display_type: :form_modal, execution_mode: :bulk,
            modal_configuration: { title: 'Select Status', confirmation_text: 'Submit' } do
  form do
    cm_section '' do
      alert_box body: "You’re updating the status for multiple tasks. The selected status will be applied to all chosen tasks.",
                type: :warning
      form_field :status, input_type: :single_select, is_required: true,
                          helper_method: :select_options_for_task_user_status
    end
  end
  on_submit do |ids|
    @tasks = ::Task.where(id: ids)
    @tasks.update!(status: params.dig(:task, :status))
    @tasks
  end
end
```

### Method Signature

```ruby
bulk_action(name: nil, display_name: nil, display_if: ->(_) { true }, redirection_url: nil, icon_name: nil, verb: nil, display_type: nil, modal_configuration: {}, route_type: nil, partial: nil, icon_style: nil, execution_mode: :individual, success_message: ->(_arg) { nil }, error_message: ->(_arg) { nil }, alert_type: :banner, &block)
```

---

## `filter`

Create a new filter for a model.

### Parameters

| Name                      | Type      | Description                                                                                                                                                                                                  |
| ------------------------- | --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `db_column_name`          | `String`  | The name of the database column.                                                                                                                                                                             |
| `filter_type`             | `String`  | The type of filter. Can be `:date`, `:multi_select`, `:range`, `:search`, `:single_select`, or `:string`.                                                                                                    |
| `placeholder`             | `String`  | The placeholder text for the filter.                                                                                                                                                                         |
| `helper_method`           | `String`  | The helper method for the filter. Should be defined in `custom_helper.rb`.                                                                                                                                   |
| `filter_with`             | `Symbol`  | Filter using the scope name on the model.                                                                                                                                                                    |
| `active_by_default`       | `Boolean` | Make the filter active by default.                                                                                                                                                                           |
| `collection`              | `Array`   | The collection of values for the filter. Use with `single_select` or `multi_select`.                                                                                                                         |
| `default_value`           | `Proc`    | A lambda providing the default value for the filter when no filter parameters are provided.                                                                                                                  |
| `allow_select_all_option` | `Boolean` | Shows a `(Select All)` option in `multi_select` filters that checks/unchecks every option (including `(Empty)`). It is UI-only: the selected option values are sent, never `cm_select_all`. Default: `true`. |

### Examples

1. Creating a filter

```ruby
filter('name', :search)
filter('created_at', :date)
filter('status', :single_select, collection: ['draft', 'published'])
filter('status', :multi_select,  helper_method: 'status_collection')
filter('age', :range)
filter('status', :multi_select, collection: ['draft', 'published'], allow_select_all_option: true)
filter('email', :string)
```

2. Creating a filter with default value lambda

```ruby
filter('status', :single_select, collection: ['draft', 'published'], default_value: -> { 'draft' })
filter('category', :multi_select, collection: ['A', 'B', 'C'], default_value: -> { ['A', 'B'] })
filter('created_at', :date, default_value: -> { "#{30.days.ago.to_date} to #{Date.today}" })
filter('user_id', :single_select, helper_method: 'user_collection', default_value: -> { Current.user.id })
```

### Method Signature

```ruby
filter(db_column_name, filter_type = nil, options = {})
```

---

## `sort_direction`

Note: ⚠️ This is a deprecated method.
Set sort direction for filters. Use `sort` instead.

---

## `sort_column`

Note: ⚠️ This is a deprecated method.
Set sort column for filters. Use `sort` instead.

---

## `alert_box`

Add an alert to the current section.

| Name             | Type     | Description                                            |
| ---------------- | -------- | ------------------------------------------------------ |
| `header`         | `String` | Alert header.                                          |
| `body`           | `String` | Alert body.                                            |
| `type`           | `Symbol` | Type: `:info`, `:success`, `:danger`, `:warning`.      |
| `partial`        | `String` | Custom partial path.                                   |
| `partial_locals` | `Hash`   | Local variables to pass to the partial. Default: `{}`. |
| `display_if`     | `Proc`   | Lambda to conditionally display alert.                 |
| `html_attrs`     | `Hash`   | Custom HTML attributes.                                |

### Examples

1. Basic info alert

```ruby
alert_box(header: "Information", body: "This is an informational message.", type: :info)
```

2. Basic info alert with custom body

```ruby
alert_box(header: "Information", body: "This is an informational message. <br>This is a break text", type: :info)
```

3. Alert with custom partial

```ruby
alert_box(partial: "/users/sessions/alert", display_if: ->(arg) { arg.present? })
```

4. Alert with partial and locals

```ruby
alert_box(partial: "cm_admin/main/default_import_notes", partial_locals: { sample_file_path: '/sample.csv' })
```

5. Alert with conditional display and custom HTML attributes

```ruby
alert_box(header: "Warning", body: "Please review your submission.", type: :warning, display_if: ->(user) { user.submissions.any?(&:incomplete?) }, html_attrs: { id: "submission-warning", data: { turbo_frame: "warnings" } }
)
```

**NOTE:** Alerts cannot be placed inside nested sections. If added within a nested section,
the alert will appear on the wrapped cm_show_section.

**NOTE:** Only the specified types (info, success, danger, warning) are supported.
Any other type will default to a standard div.

[Adding Alert](../Features/AddingAlert) For more information on how to add alerts to your model.

### Method Signature

```ruby
alert_box(header: nil, body: nil, type: nil, icon_name: nil, partial: nil, partial_locals: {}, display_if: ->(_arg) { true }, html_attrs: {})
```

---

## `sort`

Configure a sortable column for a model. Call it once for each column you want to make sortable.

### Parameters

> **Note:** Default sort direction will be ascending.

| Name                | Type      | Description                                                             |
| ------------------- | --------- | ----------------------------------------------------------------------- |
| `column`            | `String`  | The database column name. **Required**.                                 |
| `display_name`      | `String`  | The display name for the sort option.                                   |
| `default`           | `Boolean` | Whether this is the default sort column. Default is `false`.            |
| `default_direction` | `String`  | Default sort direction. Can be `'asc'` or `'desc'`. Default is `'asc'`. |
| `datatype`          | `String`  | The SQL datatype for JSONB columns (e.g., `'TIMESTAMP'`, `'INTEGER'`).  |
| `sort_with`         | `Symbol`  | Custom scope method name on the model for custom sorting logic.         |
| `display_if`        | `Proc`    | Condition to display this sort option.                                  |

### Examples

1. Sortable columns

```ruby
sort column: 'id', display_name: 'ID'
sort column: 'updated_at', display_name: 'Last Updated At'
```

2. Sortable columns with default column and direction

```ruby
sort column: 'id', display_name: 'ID', default: true, default_direction: 'desc'
sort column: 'updated_at', display_name: 'Last Updated At'
```

3. Sortable column on a JSONB attribute

`verified_at` is a JSONB column, so specify the `datatype` of the underlying value:

```ruby
sort column: 'verified_at', display_name: 'Verified At', datatype: 'TIMESTAMP'
```

4. Sortable column with display_if condition

```ruby
sort column: 'id', display_name: 'ID'
sort column: 'created_at', display_name: 'Created At', display_if: ->(obj) { current_user.admin? }
```

5. Sortable column with custom sort logic

```ruby
sort column: 'request_due_date', display_name: 'Request Due Date', sort_with: :sort_by_due_date_nulls_first
```

**Note**: Define the corresponding scope on your model:

```ruby
scope :sort_by_due_date_nulls_first, ->(direction) {
  order(Arel.sql("request_due_date #{direction} NULLS FIRST"))
}
```

6. Full example within `cm_index`

```ruby
cm_index do
  sort column: 'name', display_name: 'Name'
  sort column: 'updated_at', display_name: 'Updated At'
  sort column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc'

  column :name
  column :status, field_type: :badge
  column :created_at, field_type: :date, format: '%d %b, %Y'
end
```

### Method Signature

```ruby
sort(column:, display_name: nil, default: false, default_direction: nil, datatype: nil, sort_with: nil, display_if: nil)
```

---

## `eager_load_associations`

Configure eager loading for an action to avoid N+1 queries.

| Name           | Type    | Description                              |
| -------------- | ------- | ---------------------------------------- |
| `associations` | `Array` | List of association names to eager load. |

### Example

```ruby
eager_load_associations [:association_name]
eager_load_associations [:constant]
```

### Method Signature

```ruby
eager_load_associations(associations = [])
```

> **Note:** cm-admin resolves these associations through [`ar_lazy_preload`](https://github.com/DmitryTsepelev/ar_lazy_preload) rather than ActiveRecord `includes`. Instead of loading every association eagerly at query time, the associations are registered on the relation and loaded for all returned records in a single query on first access — same N+1 protection, deferred until actually used.
>
> Host apps can go further and remove the need to declare `eager_load_associations` at all by enabling global auto-preload in an initializer:
>
> ```ruby
> # config/initializers/ar_lazy_preload.rb
> ArLazyPreload.config.auto_preload = true
> ```
>
> With `auto_preload`, every accessed association is preloaded for the whole relation on first access — at the cost of occasionally preloading associations only a single record needs.

---

## `field`

Add a field to the show page to display model data.

### Parameters

| Name                    | Type                       | Description                                                                                                                                                                                                                                                                                                                  |
| ----------------------- | -------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `field_name`            | `Symbol`                   | The name of the field (usually a model attribute or method).                                                                                                                                                                                                                                                                 |
| `field_type`            | `Symbol`                   | The type of field. Can be `:association`, `:attachment`, `:badge`, `:boolean`, `:color_picker`, `:custom`, `:date`, `:datetime`, `:decimal`, `:drawer`, `:enum`, `:image`, `:integer`, `:link`, `:link_to_email`, `:link_to_phone`, `:money`, `:money_with_symbol`, `:rich_text`, `:string`, or `:text`. Default: `:string`. |
| `label`                 | `String`                   | Custom label for the field. Defaults to titleized field name.                                                                                                                                                                                                                                                                |
| `label_method`          | `Symbol`                   | Method to call on the association for displaying the label.                                                                                                                                                                                                                                                                  |
| `format`                | `String`                   | Format string for date/time fields (e.g., `'%d %b, %Y'`).                                                                                                                                                                                                                                                                    |
| `precision`             | `Integer`                  | Decimal precision for numeric fields. Default: `2`.                                                                                                                                                                                                                                                                          |
| `width`                 | `Integer`                  | Width for image fields. Default: `50` for images.                                                                                                                                                                                                                                                                            |
| `height`                | `Integer`                  | Height for image fields. Default: `50` for images.                                                                                                                                                                                                                                                                           |
| `helper_method`         | `Symbol`                   | Custom helper method defined in `custom_helper.rb`. Receives `record` and `field_name` as arguments.                                                                                                                                                                                                                         |
| `preview`               | `Boolean`                  | Enable preview for the field.                                                                                                                                                                                                                                                                                                |
| `link_text`             | `String`, `Symbol`         | Text for link, if Symbol is used, it will be method called from `custom_helper.rb`.                                                                                                                                                                                                                                          |
| `prefix`                | `String`                   | Prefix to prepend to the field value.                                                                                                                                                                                                                                                                                        |
| `suffix`                | `String`                   | Suffix to append to the field value.                                                                                                                                                                                                                                                                                         |
| `badge_class`           | `Hash`                     | Badge classes for `:badge` fields. Values must be `cm-badge-*` classes. Example: `{ approved: 'cm-badge-green', draft: 'cm-badge-yellow' }`. Default: `{}`.                                                                                                                                                                  |
| `badge_helper_texts`    | `Hash`                     | Helper texts for badge fields, shown as a tooltip icon next to the badge. Example: `{ approved: 'Reviewed by admin', rejected: 'Check rejection reason' }`. Default: `{}`.                                                                                                                                                   |
| `display_if`            | `Proc`                     | Lambda that takes the current object and returns boolean to conditionally display the field. Default: `->(_arg) { true }`.                                                                                                                                                                                                   |
| `association_name`      | `Symbol`                   | Name of the association for association fields.                                                                                                                                                                                                                                                                              |
| `association_type`      | `Symbol`                   | Type of association (`:belongs_to`, `:has_one`, `:polymorphic`).                                                                                                                                                                                                                                                             |
| `col_size`              | `Integer`                  | Column size in grid layout.                                                                                                                                                                                                                                                                                                  |
| `display_as_local_time` | `Boolean`                  | Whether to display datetime fields in the user's local time using the `local_time` helper. When `false`, the datetime is formatted server-side using `strftime`. Default: `true`.                                                                                                                                            |
| `timezone`              | `String`, `Symbol`, `Proc` | Timezone to use when displaying `:datetime` fields. A `String` is used as a timezone name (e.g. `'Asia/Kolkata'`), a `Symbol` calls a helper method from `custom_helper.rb` with `(record, field_name)`, and a `Proc` receives the record and returns the timezone string. Overrides `display_as_local_time`.                |

### Examples

1. Basic field

```ruby
field :title
field :created_at, field_type: :date, format: '%d %b, %Y'
```

2. Field with tag styling

```ruby
field :status, field_type: :badge, badge_class: { approved: 'cm-badge-green', draft: 'cm-badge-yellow', rejected: 'cm-badge-red' }
```

3. Field with custom helper

```ruby
field :amount, field_type: :custom, helper_method: :format_currency
```

4. Image field

```ruby
field :avatar, field_type: :image
```

5. Email and phone fields (adds a copy-to-clipboard button)

```ruby
field :email, field_type: :link_to_email
field :phone, field_type: :link_to_phone
```

6. Field with prefix and suffix

```ruby
field :price, prefix: '$', suffix: 'USD'
```

7. Conditional field display

```ruby
field :admin_notes, display_if: ->(record) { record.admin_visible? }
```

8. Field with Association

a. Belongs to association (works for `:belongs_to` and `:has_one`)

```ruby
field :title, field_type: :association, association_name: :parent, association_type: :belongs_to,
              label: 'Parent Task'
```

b. Polymorphic association

```ruby
field [{ post: 'title', user: 'full_name' }], field_type: :association, association_name: :commentable,
                                              association_type: :polymorphic, label: 'Commented on'
```

### Method Signature

```ruby
field(field_name, attributes = {})
```

---

## `form_field`

Add a field to the new or edit form for user input.

### Parameters

| Name                    | Type                       | Description                                                                                                                                                                                                                                                                                                                                                                                                   |
| ----------------------- | -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `field_name`            | `Symbol`                   | The name of the field (usually a model attribute).                                                                                                                                                                                                                                                                                                                                                            |
| `input_type`            | `Symbol`                   | The input type. Can be `:integer`, `:decimal`, `:string`, `:single_select`, `:multi_select`, `:date`, `:date_time`, `:text`, `:phone`, `:switch`, `:custom_single_select`, `:checkbox_group`, `:single_file_upload`, `:multi_file_upload`, `:hidden`, `:rich_text`, `:check_box`, `:radio_button`, `:custom_string`, `:custom_date`, `:radio_button_group`, `:color_picker`, or `:email`. Default: `:string`. |
| `label`                 | `String`                   | Custom label for the field. Defaults to titleized field name.                                                                                                                                                                                                                                                                                                                                                 |
| `collection`            | `Array`                    | Collection of options for select fields.                                                                                                                                                                                                                                                                                                                                                                      |
| `disabled`              | `Proc`                     | Lambda that takes the current object and returns boolean to disable the field. Default: `->(_arg) { false }`.                                                                                                                                                                                                                                                                                                 |
| `helper_method`         | `Symbol`                   | Custom helper method defined in `custom_helper.rb` to provide collection or custom rendering.                                                                                                                                                                                                                                                                                                                 |
| `placeholder`           | `String`                   | Placeholder text for the input. Defaults to "Enter \{field\}" or "Select \{field\}" based on input type.                                                                                                                                                                                                                                                                                                      |
| `display_if`            | `Proc`                     | Lambda that takes the current object and returns boolean to conditionally display the field. Default: `->(_arg) { true }`.                                                                                                                                                                                                                                                                                    |
| `html_attrs`            | `Hash`                     | HTML attributes for the input element. Default: `{}`.                                                                                                                                                                                                                                                                                                                                                         |
| `col_size`              | `Integer`                  | Column size in grid layout.                                                                                                                                                                                                                                                                                                                                                                                   |
| `options_url`           | `String`                   | URL for fetching options asynchronously (for custom select fields).                                                                                                                                                                                                                                                                                                                                           |
| `helper_text`           | `String`                   | Helper text displayed below the input field.                                                                                                                                                                                                                                                                                                                                                                  |
| `image_preview`         | `Boolean`                  | Show image preview for file upload fields. Default: `false`.                                                                                                                                                                                                                                                                                                                                                  |
| `can_create_new_entity` | `Boolean`                  | Allow creating a new entity from select fields via a drawer form. Default: `false`.                                                                                                                                                                                                                                                                                                                           |
| `is_required`           | `Boolean`                  | Mark field as required. If omitted, the field is automatically marked required when the model has a `presence` validator for it, or when the field is a non-optional `belongs_to` foreign key. Default: `false` when no automatic condition is met.                                                                                                                                                           |
| `default_value`         | `Proc`, `String`, `Symbol` | Default value for the field, can be a string, symbol or a proc. proc takes an argument and returns a value. symbol will be called as a method from `custom_helper.rb`.                                                                                                                                                                                                                                        |
| `timezone`              | `String`, `Symbol`, `Proc` | Timezone to use when displaying and submitting `:date_time` fields. A `String` is used as a timezone name (e.g. `'Asia/Kolkata'`), a `Symbol` calls a helper method from `custom_helper.rb` with `(record, field_name)`, and a `Proc` receives the record and returns the timezone string.                                                                                                                    |
| `label_link`            | `Hash`                     | Renders a link next to the field label. Accepts `:url` (required), `:text` (default: `'Download'`), `:icon` (CSS icon class), and `:html_attrs` (extra HTML attributes for the link). The link opens in a new tab by default and downloads the file at `:url`.                                                                                                                                                |

### Examples

1. Basic form fields

```ruby
form_field :title, input_type: :string
form_field :description, input_type: :text
form_field :email, input_type: :email
```

2. Select fields

```ruby
form_field :status, input_type: :single_select, collection: ['draft', 'published', 'archived']
form_field :category_id, input_type: :single_select, helper_method: :category_collection
form_field :tag_ids, input_type: :multi_select, helper_method: :tag_collection
```

3. Date and datetime fields

```ruby
form_field :published_at, input_type: :date
form_field :event_time, input_type: :date_time
form_field :event_time, input_type: :date_time, timezone: 'Asia/Kolkata'
form_field :event_time, input_type: :date_time, timezone: ->(record) { record.user.timezone }
form_field :event_time, input_type: :date_time, timezone: :record_timezone  # calls record_timezone(record, field_name) in custom_helper.rb
```

4. File upload fields

```ruby
form_field :avatar, input_type: :single_file_upload
form_field :documents, input_type: :multi_file_upload
```

5. Field with conditional display

```ruby
form_field :admin_notes, input_type: :text, display_if: ->(record) { current_user.admin? }
```

6. Field with helper text and required

```ruby
form_field :password, input_type: :string, helper_text: 'Minimum 8 characters', is_required: true
```

7. Field with HTML attributes

```ruby
form_field :bio, input_type: :text, html_attrs: { 'data-custom' => 'value' }
```

8. Rich text and color picker

```ruby
form_field :content, input_type: :rich_text
form_field :theme_color, input_type: :color_picker
```

9. Field with default value

```ruby
form_field :name, input_type: :string, default_value: 'draft'
form_field :name, input_type: :string, default_value: :user_name
form_field :name, input_type: :string, default_value: ->(record) { record.name }
```

10. Field with a label link

```ruby
form_field :resume, input_type: :single_file_upload,
                     label_link: { url: 'https://example.com/resume-template.docx', text: 'Download Template', icon: 'fa fa-download' }
```

### Automatic required detection

Catalyst automatically marks a form field as required when:

- the model declares `validates :field_name, presence: true`
- the field is a non-optional `belongs_to` foreign key (for example, `user_id` for `belongs_to :user`)

You can still explicitly mark a field as required using `is_required: true`, even when the model has no presence validator. The same logic applies to nested form fields based on the associated model.

### Method Signature

```ruby
form_field(field_name, input_type = :string, attributes = {})
```
