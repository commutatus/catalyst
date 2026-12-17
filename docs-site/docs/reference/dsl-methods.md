---
title: DSL Reference
sidebar_label: 📖 DSL Reference
description: Every Catalyst DSL method, with a link to the page that documents it.
sidebar_position: 1
---

# DSL Reference

Every method you can call inside a `catalyst` block, grouped by where it applies. Each method links to the page that documents it with examples.

## `catalyst` block

Model-level settings, declared once per model. See [Views](../views/index.md) and [Configuration](../customization/configuration.md).

| Method                        | What it does                                                                                                 |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------ |
| `actions`                     | Enables or disables the built-in CRUD actions (`only:` / `except:`).                                         |
| `icon_name`                   | Sidebar icon for the model. See [Views](../views/index.md).                                                  |
| `display_name`                | Label shown in the sidebar and page headers.                                                                 |
| `visible_on_sidebar`          | Hides the model from the sidebar while keeping its pages reachable.                                          |
| `comments_tab`                | Adds a comments tab to the show page. See [Comments & Mentions](../features/comments-mentions.md).           |
| `policy_scopes`               | Narrows the records a role can see. See [Roles & Permissions](../access-control/roles.md).                   |
| `default_scopes`              | Model scopes applied to every action.                                                                        |
| `override_policy`             | Uses a custom Pundit policy. See [Roles & Permissions](../access-control/roles.md).                          |
| `additional_permitted_fields` | Extra params permitted on create/update beyond the declared `form_field`s.                                   |
| `global_search_fields`        | Columns searched by global search. See [Global search](../filters-search/global-search.md).                  |
| `mcp_actions`                 | Exposes list/get/aggregate (and opt-in create/update) over MCP. See [MCP server](../features/mcp-server.md). |
| `importable`                  | Enables CSV import. See [Importers](../actions/importer.md).                                                 |
| `description`                 | Internal description of the model config.                                                                    |

## Pages

Each method declares one admin page. See [Views](../views/index.md).

| Method      | Page                                                                       |
| ----------- | -------------------------------------------------------------------------- |
| `index`     | [Index page](../views/index-page.md) — table, card or kanban listing.      |
| `show`      | [Show page](../views/show-page.md) — record detail with tabs.              |
| `new`       | [New page](../views/new-page.md) — create form.                            |
| `edit`      | [Edit page](../views/edit-page.md) — update form.                          |
| `destroy`   | [Destroy](../views/destroy.md) — delete confirmation.                      |
| `dashboard` | [Dashboards](../features/dashboards.md) — metric cards, charts and tables. |

## Page layout

Used inside a page block to structure its content. See [Page header & layout](../views/index.md), [Tabs](../views/tabs.md), [Rows](../views/rows.md) and [Sections](../views/sections.md).

| Method                | What it does                                                                                             |
| --------------------- | -------------------------------------------------------------------------------------------------------- |
| `page_title`          | Title shown at the top of the page.                                                                      |
| `page_description`    | Text (HTML allowed) below the title.                                                                     |
| `title_icon`          | Icon next to the page title, with optional link and tooltip.                                             |
| `tab`                 | A tab on a show page, including association tabs (`has_many` / `has_one`). See [Tabs](../views/tabs.md). |
| `row`                 | Lays sections out in a row (for side-by-side content). See [Rows](../views/rows.md).                     |
| `section`             | A titled section holding fields. See [Sections](../views/sections.md).                                   |
| `show_section`        | Deprecated alias of `section`.                                                                           |
| `nested_form_section` | A `section` nested inside another section. See [Sections](../views/sections.md#nested_form_section).     |
| `step`                | A step inside a form or progressive form. See [Progressive forms](../actions/progressive-form.md).       |
| `alert_box`           | A callout box on the page. See [Alerts](../actions/alerts.md).                                           |
| `use_block`           | Runs a shared DSL block (a proc) in place. See [Reusable Blocks](../views/reusable-blocks.md).           |

## Listing options

Used inside `index`. See [Index page](../views/index-page.md).

| Method                    | What it does                                                                         |
| ------------------------- | ------------------------------------------------------------------------------------ |
| `column`                  | A table column. See [Columns](../fields/columns.md).                                 |
| `all_db_columns`          | Adds a column for every database column.                                             |
| `filter`                  | A filter (search, select, range, date). See [Filters](../filters-search/filters.md). |
| `sort`                    | A sortable column. See [Sorting](../filters-search/sorting.md).                      |
| `scope_list`              | Model scopes applied to this listing only.                                           |
| `kanban_view`             | Renders the listing as a kanban board grouped by a column.                           |
| `eager_load_associations` | Associations to preload to avoid N+1 queries.                                        |

## Fields

Used inside `section`, `tab`, `step` and forms. See [Fields](../fields/show-fields.md) and [Form fields](../fields/form-fields.md).

| Method              | What it does                                                                                              |
| ------------------- | --------------------------------------------------------------------------------------------------------- |
| `field`             | Renders an attribute on a show page. See [Show fields](../fields/show-fields.md).                         |
| `form_field`        | Renders a form input. See [Form fields](../fields/form-fields.md).                                        |
| `nested_form_field` | Edits or lists a `has_many` association inline. See [Nested form fields](../views/nested-form-fields.md). |

## Actions

Used inside a page block or the `catalyst` block. See [Actions](../actions/custom-actions.md).

| Method          | What it does                                                                              |
| --------------- | ----------------------------------------------------------------------------------------- |
| `custom_action` | Declare at model level with `on: :member` or `:collection` and optional `show_in:` locations. See [Custom actions](../actions/custom-actions.md). |
| `bulk_action`   | Declare at model level to operate on authorized selected records. See [Bulk actions](../actions/bulk-actions.md). |
| `action_group`  | Group model-level custom and bulk declarations without changing their execution scope. See [Group actions](../actions/group-actions.md). |

`state_machine` declares a state machine inside the `catalyst` block (or in the model) with a block of `transition` lines. Its transitions become admin actions, bulk actions and a filter on their own. See [State machines](../actions/state-machines.md).

## Related

- [Generators](./generators.md) — every `catalyst:*` generator
- [Configuration](../customization/configuration.md) — global `Catalyst.configure` options
