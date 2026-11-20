---
title: Testing Your App
sidebar_label: 🧪 Testing Your App
description: Check every cm-admin model's config and render every admin page from one spec, then test the code your app owns.
sidebar_position: 4
---

# Testing Your App

Add one spec that checks every `cm_admin` block in your app and opens every admin page, then write tests only for the code your app owns.

## Overview

cm-admin's own suite tests the engine: filters, sorting, form inputs, exports and permissions all work when they are given a valid config. It can't know whether your config is valid. A column can name an attribute you renamed, a filter scope can take the wrong arguments, a helper can raise for some records. Those only break in your app, and the two checks below catch them without a test per model.

## Prerequisites

- `rspec-rails` and `factory_bot_rails` in the `:test` group.
- A `user` factory (named after `CmAdmin.config.user_class`) and a `cm_role` factory.

## 1. Add the spec

```ruby
# spec/cm_admin_spec.rb
require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "cm-admin", type: :request do
  it_behaves_like "a valid cm_admin configuration"
  it_behaves_like "cm_admin pages render"
end
```

That is the whole file. Both examples read your configured models when the suite loads, so a model you add later is checked without changing the spec.

| Shared example                     | What it does                                                                                                                                                               | Catches                                                                                                                                                                                |
| ---------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `"a valid cm_admin configuration"` | For each model, checks that every attribute, association, helper, partial and scope its `cm_admin` block names exists. Calls each `filter_with` scope with a sample value. | A removed or renamed attribute, a missing `helper_method` or partial, a filter scope with the wrong arguments or broken SQL, a `display_if` lambda with the wrong number of arguments. |
| `"cm_admin pages render"`          | Signs in a user whose role has every permission, creates a record from each model's factory and opens its index, new, show, edit, history and tab pages.                   | A helper or method that raises while a page renders, a page denied to a full-access admin, a 500 on any page.                                                                          |

`cm_admin pages render` fails on errors cm-admin reports while rendering, not only on the status code. When a column or field raises, cm-admin shows **ERR: Contact Support** in its place and still returns 200, so checking the status alone would pass.

## 2. Add a factory per model

Name each factory after its model, and make it valid with no arguments: `FactoryBot.create(:invoice)` must work on its own. Anything a model needs in order to be created (an associated record, a balance, a setting) goes in its factory, not in the spec.

```ruby
FactoryBot.define do
  factory :invoice do
    association :customer
    amount { 100 }
    issued_on { Date.current }
  end
end
```

A model with no factory shows as pending, with the message `no record for <Model>`. Its index page still runs, but on an empty table, so no column is exercised.

## 3. Run it in CI

`bundle exec rspec` runs both checks. To check the config alone, without the test database or factories, run:

```bash
bin/rails cm_admin:verify            # exits 1 and lists each problem
PROBE=0 bin/rails cm_admin:verify    # skip calling filter scopes
```

## Options

`it_behaves_like "a valid cm_admin configuration", ...`

| Option   | Type                     | Default | Description                                                                                                                       |
| -------- | ------------------------ | ------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `ignore` | Array of Regexp / String | `[]`    | Problems to accept. A Regexp matches part of the problem's text, e.g. `/\AInvoice action :index/`; a String must match all of it. |
| `probe`  | Boolean                  | `true`  | Call each filter and named scope with a sample value to check its arguments and SQL.                                              |

`it_behaves_like "cm_admin pages render", ...`

| Option | Type                     | Default | Description                                                   |
| ------ | ------------------------ | ------- | ------------------------------------------------------------- |
| `skip` | Array of Regexp / String | `[]`    | Models (`"Invoice"`) or pages (`"Invoice#edit"`) not to open. |
| `only` | Array of String          | all     | Open only these models' pages.                                |

To change who signs in, or which record a page opens, define these in the same group, above the `it_behaves_like` line:

```ruby
RSpec.describe "cm-admin", type: :request do
  def cm_admin_user
    FactoryBot.create(:user, :super_admin)
  end

  def cm_admin_record_for(cm_model)
    return FactoryBot.create(:invoice, :paid) if cm_model.name == "Invoice"

    FactoryBot.create(cm_model.name.underscore.to_sym)
  end

  it_behaves_like "cm_admin pages render"
end
```

## Write tests for your own code

The checks above cover your cm-admin config. Write specs by hand only for code your app owns. Don't test cm-admin's own behaviour (sorting, filter UI, form inputs, Turbo); the engine's suite covers it.

### Test a filter scope

Call the scope the way cm-admin does: with the filter value, and the operator as a second argument when the advanced filter is used.

```ruby
RSpec.describe Invoice do
  it "keeps invoices issued in the range" do
    inside = FactoryBot.create(:invoice, issued_on: Date.new(2026, 3, 10))
    FactoryBot.create(:invoice, issued_on: Date.new(2026, 5, 1))

    expect(Invoice.issued_between("2026-03-01 to 2026-03-31")).to contain_exactly(inside)
  end
end
```

### Test a custom action

Keep the `custom_action` block short and call a service from it. Test the service, not the button.

```ruby
custom_action name: "send_reminder", route_type: "member", verb: "post", path: ":id/send_reminder" do
  invoice = ::Invoice.find(params[:id])
  Invoices::SendReminder.call(invoice)
  invoice
end
```

```ruby
RSpec.describe Invoices::SendReminder do
  it "records when the reminder was sent" do
    invoice = FactoryBot.create(:invoice)

    described_class.call(invoice)

    expect(invoice.reload.reminder_sent_at).to be_present
  end
end
```

### Test what a role can see

Only where roles differ in your app. Give the role exactly the permissions it has in production, then request the page.

```ruby
RSpec.describe "Invoices for accountants", type: :request do
  include Warden::Test::Helpers

  it "lists invoices but hides delete" do
    cm_role = FactoryBot.create(:cm_role)
    cm_role.update_permissions("Invoice" => %w[index show].index_with { {"is_checked" => "1", "scope_name" => "all"} })
    cm_role.cm_permissions.reset
    login_as(FactoryBot.create(:user, cm_role:), scope: :user)

    get "/cm_admin/invoices"

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Delete")
  end
end
```

`cm_permissions.reset` matters: `update_permissions` loads the association before it inserts the new rows, so without the reset the role still looks empty to the request.

### Test the rest as usual

Model validations and callbacks, background jobs, mailers and GraphQL resolvers get ordinary model, job and request specs. Keep browser (system) specs for the few pages that depend on your own JavaScript or partials.

## Troubleshooting

### A model's pages are pending with "no record for …"

The model has no factory named after it. Add one, or define `cm_admin_record_for` for it.

### A page fails with "was denied to the signed-in user"

The default user got every permission, so the page is denied by something else: a policy scope that excludes the record, or a custom `CmAdmin::<Model>Policy`. Define `cm_admin_record_for` to create a record inside the scope.

### The config check reports a helper that exists

The helper is defined somewhere cm-admin views can't see. Define it in `app/helpers/cm_admin/custom_helper.rb`, or in a module included there.

### The config check reports a method generated at runtime

Methods defined from database rows (for example one helper per seeded constant type) don't exist on an empty test database. Load those rows in `spec/rails_helper.rb`, or add the problem to `ignore`.

## Related

- [Quickstart](./quickstart.md)
- [Roles](../access-control/roles.md)
- [Custom actions](../actions/custom-actions.md)
- [Filters](../filters-search/filters.md)
