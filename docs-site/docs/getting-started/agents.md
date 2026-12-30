---
title: Build with an AI agent
sidebar_label: 🤖 AI agents
description: A prompt that adds Catalyst to a Rails app, and the short guide a coding agent needs to build admin pages.
sidebar_position: 4
---

# Build with an AI agent

Give your coding agent this prompt, with your own models on the last line:

```text
Add an admin panel to this Rails app with Catalyst.

1. Run `bin/rails app:template LOCATION=https://docs.catalyst.betterplatforms.net/template.rb`.
   To change the path or admin user, set CATALYST_SETUP_OPTIONS="--path /admin --email admin@example.com --password password".
2. Run `bundle show better-platforms-catalyst` and follow docs-site/docs/getting-started/agents.md in that folder.
3. Add these models: <each model, and what an admin can do with it>
```

The rest of this page is written for the agent. It covers what most admin pages need, so read other pages only for something that is missing here.

## 1. Set up the app

The template adds sign-in, roles, an admin user and a Users page. It also fills `db/seeds.rb` and builds the CSS, so nothing else needs installing.

Don't write your own sign-in pages, admin controllers or layout: the gem has them. If the template stops because the app has its own sign-in, follow [Installation](./installation.md).

## 2. Add a model

Each model needs four changes.

**A concern** that describes its pages:

```ruby title="app/models/concerns/catalyst/admin/event.rb"
module Catalyst
  module Admin::Event
    extend ActiveSupport::Concern

    STATUS_BADGES = { planned: "ct-badge-yellow", live: "ct-badge-green", cancelled: "ct-badge-red" }.freeze

    included do
      catalyst do
        actions only: %i[index show new create edit update destroy]
        icon_name "fa-solid fa-calendar"

        index do
          eager_load_associations %i[venue]
          filter %i[title], :search, placeholder: "Search by title"
          filter :status, :single_select

          column :title
          column :venue_name, header: "Venue"
          column :status, field_type: :badge, badge_class: STATUS_BADGES
          column :ticket_price, field_type: :custom, helper_method: :format_amount
          column :starts_on, field_type: :date, format: "%d %b %Y"
        end

        show page_title: :title do
          tab :profile, "" do
            section "Details" do
              field :title
              field :venue_name, label: "Venue"
              field :status, field_type: :badge, badge_class: STATUS_BADGES
              field :ticket_price, field_type: :custom, helper_method: :format_amount
              field :starts_on, field_type: :date, format: "%d %b %Y"
              field :notes
            end
          end
        end

        new page_title: "Add Event" do
          section "Details" do
            form_field :title
            form_field :venue_id, input_type: :single_select, label: "Venue", helper_method: :select_options_for_venue
            form_field :status, input_type: :single_select
            form_field :ticket_price, input_type: :decimal
            form_field :starts_on, input_type: :date
            form_field :notes, input_type: :text
          end
        end

        edit page_title: "Edit Event" do
          section "Details" do
            form_field :title
            form_field :status, input_type: :single_select
          end
        end
      end
    end
  end
end
```

**The model** includes the concern. Columns and fields call methods on the record, so delegate the names of associated records:

```ruby title="app/models/event.rb"
class Event < ApplicationRecord
  include Catalyst::Admin::Event

  belongs_to :venue
  delegate :name, to: :venue, prefix: true, allow_nil: true
end
```

**Helpers** return select options and formatted values:

```ruby title="app/helpers/catalyst/custom_helper.rb"
def select_options_for_venue(_record = nil, _field_name = nil)
  ::Venue.order(:name).pluck(:name, :id)
end

def format_amount(record, field_name)
  number_to_currency(record.public_send(field_name))
end
```

**The initializer** lists the model. The sidebar follows this order:

```ruby title="config/initializers/catalyst.rb"
config.included_models = [Event, Venue, User, Catalyst::Role, Catalyst::FileImport, Catalyst::FileExport]
```

## 3. Give the role access

```bash
bin/rails db:seed
```

The seeds give the default role every permission. Run them after adding a model or an action, because until then every role is denied access to it. This is for development: on a server, turn on the permissions under **Roles** in the admin instead.

## Rules

- `actions only:` decides what is possible. For a read-only model use `%i[index show]`; leave out `new create` or `destroy` to block them. List `new` with `create`, and `edit` with `update`.
- Create and update save only the fields on the form. To make one field editable, put only that field in `edit`.
- Keep `show` in the list: Catalyst opens it after a record is saved.
- Enum columns need no options helper, for filters or forms.
- Validation messages come from the model. The form shows them and keeps what was typed.
- Inside `module Catalyst`, write app classes with a leading `::`, such as `::Venue`.
- Signing in opens the Users page. To open another, set the role's `default_redirect_path`, such as `/catalyst/events`.

## Check your work

```bash
bin/rails catalyst:verify
```

This finds columns, fields and helpers that don't exist. Fix the lines about your own models; lines starting with `Catalyst::` are about features you haven't set up.

Then start the server and sign in. It takes two steps: `/users/sign_in` asks for the email, the next page for the password. `assets:precompile` builds Catalyst's CSS in production.

## When you need more

These files are in the gem's `docs-site/docs/` folder:

| For                                   | Read                                                                |
| ------------------------------------- | ------------------------------------------------------------------- |
| Buttons that change a record          | [`actions/custom-actions.md`](../actions/custom-actions.md)         |
| Other column types                    | [`fields/columns.md`](../fields/columns.md)                         |
| Other form inputs, such as uploads    | [`fields/form-fields.md`](../fields/form-fields.md)                 |
| Other filters                         | [`filters-search/filters.md`](../filters-search/filters.md)         |
| Roles that see only some records      | [`access-control/roles.md`](../access-control/roles.md)             |
| Dashboards                            | [`features/index.md`](../features/index.md)                         |
| Every DSL method                      | [`reference/dsl-methods.md`](../reference/dsl-methods.md)           |
