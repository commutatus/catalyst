---
title: Views
sidebar_label: 🖥️ Views
doc_type: index
description: Register a model with Catalyst and choose which pages (actions) it gets.
---

# Views

Every model you register gets a set of pages: an index listing, a show page and new/edit/delete forms. You declare them in a `catalyst` block, usually in a concern under `app/models/concerns/catalyst/admin/`.

## Quick example

```ruby title="app/models/concerns/catalyst/admin/blog_post.rb"
module Catalyst
  module Admin::BlogPost
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: %i[index show new create edit update destroy history]
        icon_name "fa-solid fa-newspaper"

        index do
          column :title
        end
        show do
          tab :profile, "" do
            section "Details" do
              field :title
            end
          end
        end
      end
    end
  end
end
```

```ruby title="app/models/blog_post.rb"
class BlogPost < ApplicationRecord
  has_paper_trail
  include Catalyst::Admin::BlogPost
end
```

Then add `BlogPost` to `config.included_models` in `config/initializers/catalyst.rb`. Its pages are served under `/catalyst/blog_posts`.

## Model settings

Call these directly inside `catalyst do ... end`.

| Method                 | Default               | Description                                                                                |
| ---------------------- | --------------------- | ------------------------------------------------------------------------------------------ |
| `actions`              | all default actions   | `actions only: [...]` or `actions except: [...]`. See [Default actions](#default-actions). |
| `icon_name`            | `"fa fa-th-large"`    | Font Awesome icon shown in the sidebar.                                                    |
| `display_name`         | Model name, titleized | Name shown in the sidebar.                                                                 |
| `visible_on_sidebar`   | `true`                | Set `false` to hide the model from the sidebar and global search while keeping its pages.  |
| `description`          | `nil`                 | Model description returned to AI clients by the [MCP server](../features/mcp-server.md).   |
| `policy_scopes`        | `[Full Access]`       | Extra permission scopes. See [Roles & Permissions](../access-control/roles.md).            |
| `comments_tab`         | none                  | Adds a comments tab. See [Comments & Mentions](../features/comments-mentions.md).          |
| `global_search_fields` | none                  | Fields searched by [Global Search](../filters-search/global-search.md).                    |

## Default actions

| Action            | Route                         | Page                                                                                        |
| ----------------- | ----------------------------- | ------------------------------------------------------------------------------------------- |
| `index`           | `GET /`                       | [Index page](./index-page.md)                                                               |
| `show`            | `GET /:id`                    | [Show page](./show-page.md)                                                                 |
| `new` / `create`  | `GET /new`, `POST /`          | [New page](./new-page.md)                                                                   |
| `edit` / `update` | `GET /:id/edit`, `PATCH /:id` | [Edit page](./edit-page.md)                                                                 |
| `destroy`         | `DELETE /:id`                 | [Delete](./destroy.md)                                                                      |
| `history`         | `GET /:id/history`            | Record history. Needs `has_paper_trail` on the model ([Auditing](../features/auditing.md)). |
| `export`          | `POST /export_to_file`        | CSV/XLSX export from the index page.                                                        |

:::warning
Listing `:history` in `actions only:` on a model without `has_paper_trail` raises at boot in development and test, and logs a warning elsewhere.
:::

## Page header

These work inside any view block (`index`, `show`, `new`, …).

| Method             | Arguments                                               | Description                                                                                                                                                                       |
| ------------------ | ------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `page_title`       | `title`                                                 | Page title.                                                                                                                                                                       |
| `page_description` | `description`                                           | Shown below the title. Accepts HTML (formatting, lists, links); media is stripped, links open in a new tab, and long text is clamped to two lines with **View more / View less**. |
| `title_icon`       | `icon_name:`, `url:`, `tooltip: nil`, `display_if: nil` | Icon button next to the title linking to `url` in a new tab. Renders only when both `icon_name` and `url` are set.                                                                |

```ruby
index do
  page_title "Posts"
  page_description "<p>All posts. <strong>Drafts</strong> are only visible to editors.</p>"
  title_icon icon_name: "fa-solid fa-circle-info", url: "https://example.com/tutorial", tooltip: "Click to view tutorial"
end
```

## Related

- [Tabs](./tabs.md), [Rows](./rows.md) and [Sections](./sections.md)
- [Columns](../fields/columns.md), [Show fields](../fields/show-fields.md) and [Form fields](../fields/form-fields.md)
- [Custom actions](../actions/custom-actions.md)
