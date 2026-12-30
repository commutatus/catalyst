---
title: Quickstart
sidebar_label: 🏁 Quickstart
description: Add your first model to Catalyst — an index page, show page and forms in a few lines of DSL.
sidebar_position: 3
---

# Quickstart

Start with a working admin: sign-in, roles, an admin user and a Users page.

```bash
# New app
rails new myapp -d postgresql -m https://docs.catalyst.betterplatforms.net/template.rb

# Existing app
bin/rails app:template LOCATION=https://docs.catalyst.betterplatforms.net/template.rb
```

Start the server, open `http://localhost:3000/catalyst` and sign in as `admin@example.com` with the password `password`.

The README of your app gets buttons that [deploy it](./deploy.md) to Render or Replit.

Using a coding agent? Give it [this prompt](./agents.md) instead.

To set up each part yourself, follow [Installation](./installation.md).

## Add a model

It takes four steps: write a concern, include it in the model, register the model and give your role access to it.

```ruby title="app/models/concerns/catalyst/admin/blog_category.rb"
module Catalyst
  module Admin::BlogCategory
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: %i[index show new create edit update destroy]

        index do
          filter %i[name], :search, placeholder: "Search"
          column :name
          column :color_name
        end

        show page_title: :name do
          tab :profile, "" do
            section "Details" do
              field :name
              field :color_name
              field :created_at, field_type: :date, format: "%d %b, %Y"
            end
          end
        end

        new do
          section "Details" do
            form_field :name
            form_field :color_id, input_type: :single_select, helper_method: :select_options_for_color
          end
        end

        edit do
          section "Details" do
            form_field :name
            form_field :color_id, input_type: :single_select, helper_method: :select_options_for_color
            form_field :slug
          end
        end
      end
    end
  end
end
```

### 1. Write the admin concern

Catalyst config lives in a concern under `app/models/concerns/catalyst/admin/`, named after the model. The `catalyst` block declares which [actions](../reference/dsl-methods.md#catalyst-block) the model supports and what each page shows:

- `index` — the listing page: `filter` adds filters, `column` adds table columns. See [Index page](../views/index-page.md).
- `show` — the detail page: `tab` groups content, `section` adds a titled section, `field` renders an attribute. See [Show page](../views/show-page.md).
- `new` / `edit` — the forms: `form_field` renders an input. See [New page](../views/new-page.md) and [Edit page](../views/edit-page.md).

### 2. Include it in the model

```ruby title="app/models/blog_category.rb"
class BlogCategory < ApplicationRecord
  include Catalyst::Admin::BlogCategory
end
```

### 3. Register the model

Add the model class to `config.included_models` in `config/initializers/catalyst.rb`:

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.included_models = [BlogCategory, ...]
end
```

### 4. Give your role access

A new model is closed to every role until you grant [permissions](../access-control/roles.md) on it. If you used the command above, run the seeds, which give the default role every permission:

```bash
bin/rails db:seed
```

Otherwise, and on a server, turn them on under **Roles** in the admin.

Restart the server and open `http://localhost:3000/catalyst`: the model appears in the sidebar with its index, show and form pages.

## A complete example

A real admin page usually combines filters, badges, custom actions and richer forms. Here's a complete concern — a blog post with a publish workflow, adapted from a production app:

```ruby title="app/models/concerns/catalyst/admin/blog_post.rb"
module Catalyst
  module Admin::BlogPost
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = { draft: "ct-badge-blue", published: "ct-badge-green", archived: "ct-badge-gray" }.freeze

    included do
      catalyst do
        actions only: %i[index show new create edit update destroy]
        icon_name "fa-solid fa-newspaper"
        sort column: "published_at", display_name: "Publish Date", default_direction: "desc", default: true

        index do
          page_title "Blog Posts"

          # filters: search, selects and a custom scope
          filter %i[title description], :search, placeholder: "Search"
          filter :status # enum columns get a multi-select with their values automatically
          filter :blog_category_id, :single_select, helper_method: :select_options_for_blog_category
          filter :is_featured, :single_select, helper_method: :ct_boolean_filter_options, filter_with: :featured

          # a row-level action that opens a form modal
          custom_action name: "publish", path: ":id/publish", route_type: "member", verb: :patch,
            display_type: :form_modal, icon_name: "fa fa-check",
            display_if: ->(post) { post.draft? },
            modal_configuration: { title: "Publish Post", confirmation_text: "Publish" } do
            form do
              alert_box body: "Publishing makes the post visible on the live website.", type: :info
              section "" do
                form_field :published_at, input_type: :date, label: "Publish Date", is_required: true
              end
            end
            on_submit do
              post = ::BlogPost.find(params[:id])
              post.publish(published_at: params[:blog_post][:published_at])
              post
            end
          end

          column :title
          column :blog_category_name, header: "Category"
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :published_at, field_type: :date, format: "%d %b %Y", header: "Publish Date"
        end

        show page_title: :title do
          tab :profile, "" do
            section "Blog post details" do
              field :title
              field :description
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :featured_image, field_type: :image
              field :blog_category_name, label: "Category"
              field :published_at, field_type: :date, format: "%d %b, %Y",
                display_if: ->(post) { post.published_at.present? }
              field :content, field_type: :rich_text
            end
            section "Log details" do
              field :created_at, field_type: :date, format: "%d %b, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y"
            end
          end
        end

        new page_title: "Add Blog Post" do
          section "Details" do
            form_field :title
            form_field :description, input_type: :text
            form_field :content, input_type: :rich_text
            form_field :featured_image, input_type: :single_file_upload
            form_field :is_featured, input_type: :switch, label: "Featured?"
            form_field :blog_category_id, input_type: :single_select,
              helper_method: :select_options_for_blog_category, can_create_new_entity: true
          end
        end

        edit page_title: "Edit Blog Post" do
          section "Details" do
            form_field :title
            form_field :description, input_type: :text
            form_field :featured_image, input_type: :single_file_upload
            form_field :is_featured, input_type: :switch, label: "Featured?"
            form_field :blog_category_id, input_type: :single_select,
              helper_method: :select_options_for_blog_category, can_create_new_entity: true
            form_field :published_at, input_type: :date, label: "Publish Date",
              html_attrs: { data: { max_date: "today" } }
            form_field :content, input_type: :rich_text
          end
        end
      end
    end
  end
end
```

The `helper_method` referenced above returns `[label, value]` pairs from an admin helper (enum columns like `status` don't need one — their values are inferred from the model's `enum`):

```ruby title="app/helpers/catalyst/blog_posts_helper.rb"
def select_options_for_blog_category(_record = nil, _field_name = nil)
  BlogCategory.all.map { |c| [c.name, c.id] }
end
```

## Recipes

### Show a dropdown for an association

Use `input_type: :single_select` with a `helper_method` that returns `[label, value]` pairs, defined in an admin helper (`app/helpers/catalyst/`). Add `can_create_new_entity: true` to let admins create the associated record inline.

See [Select options](../fields/select-options.md).

### Add a status badge column

```ruby
column :status, field_type: :badge, badge_class: { draft: "ct-badge-yellow", published: "ct-badge-green" }
```

See [Status badges](../fields/status-badges.md).

### Filter by a field

```ruby
filter %i[status], :single_select # helper_method is optional for enum columns
filter %i[created_at], :date
```

See [Filters](../filters-search/filters.md).

### Add a namespaced model

A model inside a module, such as `Billing::Invoice`, works the same way. Its concern mirrors the namespace:

```ruby title="app/models/concerns/catalyst/admin/billing/invoice.rb"
module Catalyst
  module Admin::Billing
    module Invoice
      extend ActiveSupport::Concern

      included do
        catalyst do
          # ...
        end
      end
    end
  end
end
```

```ruby title="app/models/billing/invoice.rb"
module Billing
  class Invoice < ApplicationRecord
    include Catalyst::Admin::Billing::Invoice
  end
end
```

Register it as `Billing::Invoice` in `config.included_models`. Everything Catalyst derives from the model name folds the namespace in with underscores:

| What                                  | Name                                                                                  |
| ------------------------------------- | ------------------------------------------------------------------------------------- |
| Admin URL                             | `/catalyst/billing_invoices`                                                          |
| Route helpers                         | `ct_index_billing_invoice_path`, `ct_show_billing_invoice_path`, …                    |
| Form params                           | `billing_invoice[...]`                                                                |
| Custom views                          | `app/views/catalyst/billing_invoice/`                                                 |
| MCP tools                             | `billing_invoice_list`, `billing_invoice_get`, …                                      |
| Factory for [app tests](./testing.md) | `:billing_invoice`                                                                    |

Two models can't fold to the same name: registering both `Billing::Invoice` and `BillingInvoice` raises an error at boot. Permissions and `associated_model_name` keep the full class name, `"Billing::Invoice"`.

## Next steps

- [Views](../views/index.md) — every page type and its DSL
- [Filters & Search](../filters-search/filters.md)
- [Custom actions](../actions/custom-actions.md)
- [Roles & Permissions](../access-control/roles.md)
