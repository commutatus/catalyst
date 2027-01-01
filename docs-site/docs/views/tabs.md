---
title: Tabs
sidebar_label: 🗂️ Tabs
description: Split a show page into tabs, including tabs that list has_many or has_one associations.
sidebar_position: 6
---

# Tabs

`tab` adds a tab to the show page. A tab with an empty action name (`""`) holds the record's own fields; any other tab gets its own route (`/:id/<action_name>`) and usually lists an association.

## Quick example

```ruby
show page_title: :title do
  tab :profile, "" do
    section "Details" do
      field :title
      field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
    end
  end

  tab :comments, "comment", associated_model: "comments", layout_type: "ct_association_index" do
    column :message
  end
end
```

## Options

```ruby
tab(tab_name, action_name, associated_model: nil, layout_type: nil, layout: nil, partial: nil, display_if: nil, show_count: true, view_type: nil, associated_model_name: nil, allow_create_action: -> { true }, eager_load_associations: nil, relationship_type: :has_many, group_name: nil, &block)
```

| Name                      | Type               | Default       | Description                                                                 |
| ------------------------- | ------------------ | ------------- | --------------------------------------------------------------------------- |
| `tab_name`                | `String \| Symbol` | required      | Tab label.                                                                  |
| `action_name`             | `String`           | required      | `""` for the main tab; otherwise a unique action name used in routes and permissions. |
| `associated_model`        | `String \| Symbol` | `nil`         | Association on the record to list (e.g. `"comments"`).                      |
| `layout_type`             | `String`           | `nil`         | `ct_association_index` (list) or `ct_association_show` (single record).     |
| `layout`                  | `String`           | `nil`         | Layout of the tab.                                                          |
| `partial`                 | `String`           | `nil`         | Render this partial as the tab content.                                     |
| `display_if`              | `Proc`             | `nil`         | Lambda returning whether to show the tab.                                   |
| `view_type`               | `Symbol`           | `nil`         | `:table` or `:card` for association lists.                                  |
| `show_count`              | `Boolean`          | `true`        | Show the record count badge.                                                |
| `associated_model_name`   | `String`           | inferred      | Class name of the associated model when it differs from the association.    |
| `allow_create_action`     | `Proc \| false`    | `-> { true }` | Whether the Add button is shown in the tab. `false` also removes the tab's "New" permission from **Roles → Permissions**. |
| `eager_load_associations` | `Array`            | `nil`         | Associations to preload for the listed records.                             |
| `relationship_type`       | `Symbol`           | `:has_many`   | `:has_many` or `:has_one`. See [Has One Tab](./has-one-tab.md).             |
| `group_name`              | `String \| Symbol` | `nil`         | Group this tab under a dropdown menu with other tabs sharing the name.    |

:::note
After adding an association tab, enable its permission for each role in **Roles → Permissions**.
:::

## Recipes

### List an association in a tab

Pass the association name as `associated_model` and declare its `column`s — the tab renders an index-style table of the associated records, scoped to the parent:

```ruby
show page_title: :title do
  tab :applications, "job_applications", associated_model: :job_applications,
    layout_type: "ct_association_index", associated_model_name: "JobApplication" do
    column :user_full_name, header: "Applicant"
    column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
    column :created_at, field_type: :datetime, format: "%d %b, %Y %H:%M", header: "Applied At"
  end
end
```

Use `associated_model_name` when the class can't be inferred from the association name, `view_type: :card` for a card grid, `show_count: false` to hide the count badge, and `eager_load_associations: %i[user]` to avoid N+1 queries in the list.

### Render a partial as the tab content

For content that doesn't fit fields or columns — charts, custom markup — point `partial` at a view:

```ruby
tab :permissions, "permissions", layout_type: "ct_association_show",
  partial: "/catalyst/roles/permissions"
```

The partial renders with the record available, the same way a `display_type: :page` [custom action](../actions/custom-actions.md) partial does.

### Hide a tab conditionally

```ruby
tab :constant_maps, "constant_maps", display_if: ->(record) { record.is_active? } do
  column :name
end
```

### Group tabs under a dropdown

Pass the same `group_name` to related tabs and they collapse into one dropdown item in the tab bar:

```ruby
show page_title: :name do
  tab :profile, "" do
    section "Details" do
      field :name
    end
  end

  tab :booths, "booths", associated_model: "booths", group_name: "Booth Management" do
    column :name
  end

  tab :booth_categories, "booth_categories", associated_model: "booth_categories",
    group_name: "Booth Management" do
    column :name
  end
end
```

- The group renders at the position of its first declared member, so order groups the same way you order tabs.
- When a grouped tab is active, its parent menu item is highlighted and the selected tab is marked inside the menu.
- Each tab's `display_if` still applies individually; a group hides when every tab in it is hidden.
- The label is looked up in I18n under `group_name`, falling back to the name itself.

## Related

- [Show page](./show-page.md)
- [Has One Tab](./has-one-tab.md)
- [Rows](./rows.md) and [Sections](./sections.md)
