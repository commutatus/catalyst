---
title: Testing Your App
sidebar_label: 🧪 Testing Your App
description: Check every cm-admin model definition and render every admin page from one spec.
sidebar_position: 4
---

# Testing Your App

One spec checks every `cm_admin` block in your app and opens every admin page. cm-admin's own suite already tests the engine, so you only test your model definitions and the code your app owns.

## 1. Set up

Add one line to `spec/rails_helper.rb`, after `require "rspec/rails"`:

```ruby
# spec/rails_helper.rb
require "cm_admin/testing/rspec"
```

That is the whole setup. Every request spec now has the cm-admin helpers and matchers: a spec under `spec/requests/` (when you use `infer_spec_type_from_file_location!`) or one tagged `type: :request`.

Put the line in `rails_helper.rb`, not in a spec file. The helpers only reach specs that are loaded after it, and cm-admin warns if it is loaded too late.

Request specs render real pages, so cm-admin's CSS has to be built first. `bin/rails test:prepare` (and `bin/rails spec`) builds it; if your CI calls `rspec` directly, run `bin/rails test:prepare` before it.

## 2. Add the spec

```ruby
# spec/requests/cm_admin_spec.rb
require "rails_helper"

RSpec.describe "cm-admin", type: :request do
  it_behaves_like "valid cm_admin model definitions"
  it_behaves_like "cm_admin pages render"
end
```

- **`valid cm_admin model definitions`** checks that every attribute, association, helper, partial and scope a `cm_admin` block names exists, and calls each `filter_with` scope to check its arguments.
- **`cm_admin pages render`** signs in a full-access user and opens every page a model declares (see the table below). It also fails on fields that show **ERR: Contact Support**, which still return 200.

| Declared in the `cm_admin` block                          | What is opened                            | Example id                           |
| --------------------------------------------------------- | ----------------------------------------- | ------------------------------------ |
| Default actions and tabs                                  | index, new, show, edit, history, each tab | `Invoice#show`                       |
| `custom_action` with `display_type: :page`/`:form_page`   | The page (`GET` actions only)             | `Invoice#preview`                    |
| `custom_action` with `display_type: :modal`/`:form_modal` | The modal content, without submitting it  | `Invoice#approve`                    |
| `cm_dashboard`                                            | The dashboard and each widget             | `Invoice#dashboard/revenue_1a2b3c4d` |
| `importable`                                              | The import form                           | `Invoice#import`                     |

It needs `rspec-rails`, `factory_bot_rails`, and a `user` and `cm_role` factory.

## 3. Add a factory per model

Name each factory after its model, and make `FactoryBot.create(:invoice)` work with no arguments. Put whatever a model needs to be created in its factory, not in the spec. A model with no factory shows as pending.

## 4. Run it in CI

`bundle exec rspec` runs both checks. `bin/rails cm_admin:verify` checks the model definitions alone, without factories.

## Options

| Option                          | Example                                                                           |
| ------------------------------- | --------------------------------------------------------------------------------- |
| Accept a reported problem       | `ignore: [/\AInvoice action :index/]`                                             |
| Don't call filter scopes        | `probe: false`                                                                    |
| Don't open some models or pages | `skip: ["Invoice", "Payment#edit", /dashboard/]`                                  |
| Open only some models or pages  | `only: ["Invoice", "Payment#show"]`                                               |
| Change the user or record       | Define `cm_admin_user` or `cm_admin_record_for(cm_model)` above `it_behaves_like` |

`skip` and `only` take model names, page ids and regular expressions. Naming a dashboard also covers its widgets.

## Spec helpers (experimental)

:::caution Experimental
The helpers below are new and may change in a minor release.
:::

In any request spec you pass names from the `cm_admin` block; the helpers work out paths and permissions.

```ruby
require "rails_helper"

RSpec.describe "Invoice admin", type: :request do
  let(:invoice) { create(:invoice) }

  it "lets an accountant view but not edit" do
    cm_admin_sign_in(role: cm_admin_role(Invoice => %i[index show]))

    get cm_admin_path(Invoice, :show, invoice)
    expect(response).to have_http_status(:ok)

    get cm_admin_path(Invoice, :edit, invoice)
    expect(response).to redirect_to("/cm_admin/access-denied")
  end
end
```

| Helper                                      | What it does                                                                                                                                                                                                                                                                           |
| ------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `cm_admin_sign_in`                          | Signs in a new user whose role has every permission the permissions screen could grant, on every action of every model, with the `all` scope. `display_if` conditions and `override_policy` policies still apply. Pass `role:` to sign in a restricted user instead. Returns the user. |
| `cm_admin_sign_in(role: role)`              | Signs in a new user with that role.                                                                                                                                                                                                                                                    |
| `cm_admin_sign_in(user)`                    | Signs in a user you built. Add `role:` to change their role first.                                                                                                                                                                                                                     |
| `cm_admin_role(Invoice => %i[index show])`  | Builds a `CmRole` with those actions. `:new` also grants create, and `:edit` also grants update.                                                                                                                                                                                       |
| `cm_admin_role(Invoice => {index: :own})`   | Grants an action within a `policy_scopes` scope.                                                                                                                                                                                                                                       |
| `cm_admin_role(Invoice => :all)`            | Grants every action of the model. `cm_admin_role` alone builds a role with no permissions.                                                                                                                                                                                             |
| `cm_admin_path(Invoice, :approve, invoice)` | The path of an action. Member actions need the record.                                                                                                                                                                                                                                 |

In every request spec, cm-admin also:

- signs the user out after each example;
- fails the example if cm-admin rescued and reported an error while it ran, such as a column that shows **ERR: Contact Support**. Such a page still returns 200, so nothing else would catch it.

An example that expects cm-admin to report an error opts out of that check, alone or as a group:

```ruby
it "shows the error marker when a column fails", cm_admin_errors: :allow do
  # ...
end
```

Only request specs are covered:

- **Controller specs** are not supported. Convert them to request specs, which Rails and rspec-rails recommend anyway.
- **System specs** are not covered yet.
- To use the helpers in another kind of group, `include CmAdmin::Testing::RequestHelpers` in it.

**The helpers are strict.** An action or policy scope the model does not declare raises an `ArgumentError` that lists the declared names, so a typo cannot make a spec pass by testing nothing:

```
LeaveRequest has no cm_admin action :aprove. Declared: :approve, :cancel, :index, ...
```

A request that raises, such as a record outside the user's policy scope (a 404), signs the user out of the test session. The helpers sign in again before each request they make; after such a request, call `cm_admin_sign_in(user)` again before a plain `get` or `post` of your own.

New users are built with your `user` factory. Records are yours to build: the helpers never create them.

## What to test by hand

- **Filter scopes:** call them as cm-admin does, `Invoice.issued_between("2026-03-01 to 2026-03-31")`.
- **Custom actions:** keep the block to a service call and test the service.
- **Roles:** only where roles see different things. Build them with `cm_admin_role`.
- Models, jobs, mailers and GraphQL get ordinary specs. Don't test cm-admin's own UI.

## Related

- [Roles](../access-control/roles.md)
- [Custom actions](../actions/custom-actions.md)
- [Filters](../filters-search/filters.md)
