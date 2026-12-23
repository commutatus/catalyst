---
title: Testing Your App
sidebar_label: 🧪 Testing Your App
description: Check every Catalyst model definition, admin page, filter, remote select and action with one command.
sidebar_position: 4
---

# Testing Your App

One command checks every `catalyst` block in your app, opens every admin page, runs every index filter, searches every remote select and presses every action. New models, pages and filters are covered without touching anything. Catalyst's own suite already tests the engine, so you only test your model definitions and the code your app owns.

The checks live in Catalyst. Your app only holds its factories.

## 1. Set up

Add the test gems to your `Gemfile`:

```ruby
# Gemfile
group :development, :test do
  gem "rspec-rails"
  gem "factory_bot_rails" # or "fabrication"
end
```

Draft the factories, then run the checks:

```bash
bin/rails catalyst:factories
bin/rails catalyst:test
```

You need no `rails_helper.rb`, spec file or generator. If your app has a `spec/rails_helper.rb`, the command uses it.

### Your own specs

To use the Catalyst helpers and matchers in specs you write, add one line to `spec/rails_helper.rb`, after `require "rspec/rails"`:

```ruby
# spec/rails_helper.rb
require "catalyst/testing/rspec"
```

Every request spec then has them: a spec under `spec/requests/` (when you use `infer_spec_type_from_file_location!`) or one tagged `type: :request`. Put the line in `rails_helper.rb`, not in a spec file. The helpers only reach specs that are loaded after it, and Catalyst warns if it is loaded too late.

## 2. What it checks

It runs these checks for every model your app declares. Models that ship with Catalyst are left out. You can also use each one on its own in a spec:

- **`valid catalyst model definitions`** checks that every attribute, association, helper, partial and scope a `catalyst` block names exists, and calls each `filter_with` scope to check its arguments.
- **`catalyst pages render`** signs in a full-access user and opens every page a model declares (see the table below). It also fails on fields that show **ERR: Contact Support**, which still return 200.
- **`catalyst filters`** runs every index filter with a sample value. On its own it takes a model: `it_behaves_like "catalyst filters", Invoice`.
- **`catalyst option search`** types each word of an option's label into every select that uses [`fetch_config`](../fields/select-options.md#remote-options), and fails if the option is not found. Users search for what they see, so a label that shows a city needs a search that covers the city.
- **`catalyst actions run`** presses every custom and bulk action once and fails if it crashes. See [Custom actions](#custom-actions).

| Declared in the `catalyst` block                          | What is opened                            | Example id                           |
| --------------------------------------------------------- | ----------------------------------------- | ------------------------------------ |
| Default actions and tabs                                  | index, new, show, edit, history, each tab | `Invoice#show`                       |
| `custom_action` with `display_type: :page`/`:form_page`   | The page (`GET` actions only)             | `Invoice#preview`                    |
| `custom_action` with `display_type: :modal`/`:form_modal` | The modal content, without submitting it  | `Invoice#approve`                    |
| `dashboard`                                               | The dashboard and each widget             | `Invoice#dashboard/revenue_1a2b3c4d` |
| `importable`                                              | The import form                           | `Invoice#import`                     |

## 3. Add a factory per model

Draft all the missing ones at once:

```bash
bin/rails catalyst:factories
```

It reads each model's columns, enums, validations and required associations, writes a factory (or a fabricator, if your app uses Fabrication), then builds one record of every model and lists the ones that fail:

```
created  spec/factories/invoices.rb
created  spec/factories/payments.rb

11 of 12 models can be built

Fix these 1:
  Payment: RecordInvalid: Validation failed: Invoice must be approved
```

What is left are your app's own rules, so fix those by hand. It never changes a file that exists, so you can run it again after adding a model. It also reports existing factories that are broken. It runs in the test environment, rolls back the records it builds, and exits with an error while any model fails.

It covers the user model, the models with a `catalyst` block and the models they require. To choose others:

| Option                   | What it covers                                                              |
| ------------------------ | --------------------------------------------------------------------------- |
| `ALL=1`                  | Every model that inherits from `ApplicationRecord`                          |
| `ONLY=Invoice,Payment`   | Just these models and the ones they require                                 |
| `EXCEPT=AuditLog`        | Leaves these out; combines with the options above                           |
| `STYLE=fabrication`      | Writes `fabrication` or `factory_bot` definitions, if your app has both     |

Name each factory or fabricator after its model, and make `FactoryBot.create(:invoice)` or `Fabricate(:invoice)` work with no arguments. Put whatever a model needs to be created in its factory, not in the spec.

**A model with no factory fails** on the pages that show or list records, on its filters and in `"catalyst access"`, because nothing would be tested. Add the factory, or leave the model out with `skip:`. A factory that raises fails with its own error, so don't rescue errors in `catalyst_record_for`.

## 4. Run it in CI

```bash
bin/rails catalyst:test
```

One command for CI and for your own machine. It:

1. Creates an empty test database and loads `db/seeds.rb` into it, so a broken seed fails the build.
2. Empties the database again, so your specs never depend on seeded records.
3. Runs the checks above and your app's own specs.

```
== Result
passed  Database
FAILED  Seed
passed  Specs
```

It exits with an error if any step fails. The specs run even when the seed fails, so you see every problem at once.

To change what is checked, add a spec with [options](#options) such as `skip:`. The command then uses yours instead of its own:

```ruby
# spec/requests/catalyst_spec.rb
require "rails_helper"

RSpec.describe "Catalyst", type: :request do
  it_behaves_like "a catalyst host app", skip: ["Invoice#pay"]
end
```

It always runs in the test environment and **empties the test database**. It refuses to start if the test environment uses the same database as another environment. Build your assets first, as you would for `rspec`.

### GitHub Actions

Catalyst's repository has a shared workflow that sets up Ruby, Node and PostgreSQL, builds the assets and runs `catalyst:test`. Your app only needs this file:

```yaml
# .github/workflows/test.yml
name: Tests

on: [push]

jobs:
  test:
    uses: commutatus/catalyst/.github/workflows/host-app-tests.yml@main
    secrets:
      gems-password: ${{ secrets.BUNDLE_GEMS__BETTERPLATFORMS__DEV }}
```

It sets `DATABASE_URL`, so the app needs no `database.yml` for CI. Pass these under `with:` when you need them:

| Input              | Default         | Use it for                                                                  |
| ------------------ | --------------- | --------------------------------------------------------------------------- |
| `packages`         | none            | Extra Ubuntu packages, such as `libvips42t64`                               |
| `setup`            | none            | Shell commands to run after the gems are installed                          |
| `postgres-version` | `17`            | Matching your production database                                           |
| `runner`           | `ubuntu-latest` | Another GitHub runner                                                       |

The optional secrets are `gems-password`, `rails-master-key` (for encrypted test credentials) and `fontawesome-token`.

Once the workflow passes, make it a required check in the repository's branch rules, so a failing pull request cannot be merged.

`bundle exec rspec` runs the specs without the seed. `bin/rails catalyst:verify` checks the model definitions alone, without factories.

## Options

| Option                          | Example                                                                           |
| ------------------------------- | --------------------------------------------------------------------------------- |
| Accept a reported problem       | `ignore: [/\AInvoice action :index/]`                                             |
| Don't call filter scopes        | `probe: false`                                                                    |
| Don't open some models or pages | `skip: ["Invoice", "Payment#edit", /dashboard/]`                                  |
| Don't search one select         | `skip: ["Invoice#index filter :vendor_id"]`                                       |
| Open only some models or pages  | `only: ["Invoice", "Payment#show"]` (`catalyst pages render` only)                |
| Change the user or record       | Define `catalyst_user` or `catalyst_record_for(ct_model)` above `it_behaves_like` |

`skip` and `only` take model names, page ids and regular expressions. Naming a dashboard also covers its widgets. `skip` does not affect the definition check; use `ignore` for that.

When `catalyst option search` says a select lists no options, its scope found nothing for the record your factory builds. Have the factory create what the scope needs, or skip that select.

## Custom actions

A crash inside an action is easy to miss, because Catalyst shows it to the user as a normal error alert. `catalyst actions run` presses each `:button`, `:modal`, `:form_modal` and `:form_page` action, and each bulk action, on a record your factory builds. It fills in the form from what the page offers: existing values, the first option of each select, and sample text.

- **It fails** when the code breaks, for example with a `NoMethodError`, an unknown column or a block that returns `nil`.
- **It covers workflows**: each `state_machine` move is pressed on a record in a state that allows it.
- **It passes** when the action works or refuses the record, for example with "Only pending requests can be approved".

It can't tell whether an action did the right thing, so test your workflows yourself:

```ruby
it "goes from draft to approved" do
  catalyst_sign_in
  claim = create(:expense_claim)

  expect(catalyst_run(claim, :submit)).to succeed
  expect(catalyst_run(claim, :approve)).to succeed
  expect(claim.reload).to be_approved
end
```

An action it can't press is listed as pending with the reason, so you know which ones need a spec of their own:

| Pending because                    | What it means                                                                                                   |
| ---------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| Not offered for any record         | `display_if` was false for the factory's record, for one owned by the signed-in user, for each enum and boolean value, and for each combination of `state_machine` states |
| Nothing to fill in for a field     | A required file, or a select with no options                                                                    |
| Calls a service                    | The action tried to reach another machine. The connection is blocked, so nothing real is sent                   |

Jobs are queued but not run. Connections made by a program or library outside Ruby's own sockets, such as `curl`, are not blocked: use `skip: ["Invoice#pay"]` for those. `:route`, `:page` and `:link` actions are not pressed.

## Spec helpers

In any request spec you pass names from the `catalyst` block; the helpers work out paths and permissions.

```ruby
require "rails_helper"

RSpec.describe "Invoice admin", type: :request do
  let(:invoice) { create(:invoice) }

  it "lets an accountant view but not edit" do
    catalyst_sign_in(role: catalyst_role(Invoice => %i[index show]))

    get catalyst_path(Invoice, :show, invoice)
    expect(response).to have_http_status(:ok)

    get catalyst_path(Invoice, :edit, invoice)
    expect(response).to redirect_to("/cm_admin/access-denied")
  end
end
```

| Helper                                      | What it does                                                                                                                                                                                                                                                                           |
| ------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `catalyst_sign_in`                          | Signs in a new user whose role has every permission the permissions screen could grant, on every action of every model, with the `all` scope. `display_if` conditions still apply. Pass `role:` to sign in a restricted user instead. Returns the user.                                     |
| `catalyst_sign_in(role: role)`              | Signs in a new user with that role.                                                                                                                                                                                                                                                    |
| `catalyst_sign_in(user)`                    | Signs in a user you built. Add `role:` to change their role first.                                                                                                                                                                                                                     |
| `catalyst_sign_out`                         | Signs the user out, so the next request arrives with nobody signed in. |
| `catalyst_role(Invoice => %i[index show])`  | Builds a `Catalyst::Role` with those actions. `:new` also grants create, and `:edit` also grants update.                                                                                                                                                                                       |
| `catalyst_role(Invoice => {index: :own})`   | Grants an action within a `policy_scopes` scope.                                                                                                                                                                                                                                       |
| `catalyst_role(Invoice => :all)`            | Grants every action of the model. `catalyst_role` alone builds a role with no permissions.                                                                                                                                                                                             |
| `catalyst_path(Invoice, :approve, invoice)` | The path of an action. Member actions need the record.                                                                                                                                                                                                                                 |

In every request spec, Catalyst also:

- signs the user out after each example;
- fails the example if Catalyst rescued and reported an error while it ran, such as a column that shows **ERR: Contact Support**. Such a page still returns 200, so nothing else would catch it.

An example that expects Catalyst to report an error opts out of that check, alone or as a group:

```ruby
it "shows the error marker when a column fails", catalyst_errors: :allow do
  # ...
end
```

Only request specs are covered:

- **Controller specs** are not supported. Convert them to request specs, which Rails and rspec-rails recommend anyway.
- **System specs** are not covered yet.
- To use the helpers in another kind of group, `include Catalyst::Testing::RequestHelpers` in it.

**The helpers are strict.** An action or policy scope the model does not declare raises an `ArgumentError` that lists the declared names, so a typo cannot make a spec pass by testing nothing:

```
LeaveRequest has no catalyst action :aprove. Declared: :approve, :cancel, :index, ...
```

A request that raises, such as a record outside the user's policy scope (a 404), signs the user out of the test session. The helpers sign in again before each request they make; after such a request, call `catalyst_sign_in(user)` again before a plain `get` or `post` of your own.

New users are built with your `user` factory. Records are yours to build: the helpers never create them.

### Index pages

`catalyst_index` opens a model's index as the signed-in user and returns what the table lists. Name filters and sort columns as the `catalyst` block declares them; the helper encodes each value for its filter type.

```ruby
it "lists the paid invoices of March, largest first" do
  catalyst_sign_in
  small = create(:invoice, status: :paid, total: 100, issued_on: Date.new(2026, 3, 5))
  large = create(:invoice, status: :paid, total: 900, issued_on: Date.new(2026, 3, 9))
  create(:invoice, status: :draft, issued_on: Date.new(2026, 3, 7))

  index = catalyst_index(Invoice,
    filters: {status: "paid", issued_on: Date.new(2026, 3, 1)..Date.new(2026, 3, 31)},
    sort: {total: :desc})

  expect(index).to list_records(large, small).in_order
  expect(index).to have_column(:total).with_value(large, "₹900.00")
end
```

| Option               | Example                                              | Notes                                                                                 |
| -------------------- | ---------------------------------------------------- | ------------------------------------------------------------------------------------- |
| `search:`            | `search: "acme"`                                     | Needs a `:search` filter on the index.                                                |
| `filters:`           | `filters: {status: "paid", customer_id: customer}`   | Select filters take a value, a record or an array; `:date` and `:range` take a range. |
| `advanced:`          | `advanced: [{filter: :email, condition: :is_empty}]` | Conditions of the advanced filter. Optional `value:` and `operator: :or`.             |
| `sort:`              | `sort: {total: :desc}`                               | A column declared with `sort column:`, plus `created_at` and `updated_at`.            |
| `page:`, `per_page:` | `page: 2, per_page: 10`                              | `per_page` must be one of the sizes the page offers.                                  |
| `default_filters:`   | `default_filters: false`                             | Skips the filters' `default_value`. They apply otherwise, as they do for a user.      |
| `as:`                | `as: accountant`                                     | Signs that user in first, to check what their policy scope lets them see.             |

| Matcher                                          | Passes when                                                                       |
| ------------------------------------------------ | --------------------------------------------------------------------------------- |
| `list_records(a, b)`                             | The page lists exactly these records. Add `.in_order` to check the order.         |
| `not_to list_records(a, b)`                      | None of these records is listed.                                                  |
| `include_records(a, b)`                          | These records are among the listed ones. `.in_order` checks their relative order. |
| `list_count(3)`                                  | The page reports 3 records in total, across all pages.                            |
| `have_column(:total)`                            | The column is shown.                                                              |
| `have_column(:total).with_value(invoice, "900")` | The column shows that text for the record. A regular expression works too.        |
| `have_column(:notes).hidden`                     | The column is in the table but hidden by default (`viewable: false`).             |

Things to know:

- **Only the first page is seen.** `list_records` compares against the rows of one page (20 by default). Filter down to the records under test, or pass `page:`.
- **Build the expected order with a query**, such as `Invoice.order(total: :desc).to_a`, when rows can tie.
- **Date filters take dates.** The page sends whole dates, so a `Time` raises. For a datetime column the end date means midnight at the start of that day, exactly as in the browser.
- An undeclared filter, sort column or column name raises an `ArgumentError` listing the declared ones.
- **Card and kanban views are read too.** Pass `view_type: :card` or `:kanban` to assert what those views list. On the kanban view, `.in_order` follows the column grouping, and `list_count` and `.hidden` need the table or card view.

`"catalyst filters"` runs every filter an index declares once, with a sample value, and fails on an error. It catches a `filter_with` scope that raises:

```ruby
RSpec.describe "Invoice filters", type: :request do
  it_behaves_like "catalyst filters", Invoice
end
```

### Custom and bulk actions

`catalyst_run` submits a custom action for a record and tells you how it went. A failing action still redirects with the error in a flash or a modal, so the helpers read the outcome from Catalyst itself, not from the response.

```ruby
it "approves a pending invoice" do
  catalyst_sign_in
  invoice = create(:invoice, status: :pending)

  expect(invoice).to offer_action(:approve)
  expect(catalyst_run(invoice, :approve)).to succeed
  expect(invoice.reload).to be_approved
end

it "refuses to approve without a reviewer" do
  catalyst_sign_in
  invoice = create(:invoice, status: :pending, reviewer: nil)

  expect(catalyst_run(invoice, :approve)).to fail_with("Reviewer can't be blank")
end
```

| Helper                                                          | What it does                                                                                             |
| --------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `catalyst_run(invoice, :approve)`                               | Submits the action with its declared verb and path. Pass the model for a collection action.              |
| `catalyst_run(invoice, :reject, params: {reason: "Duplicate"})` | Sends the fields of a `:form_modal` or `:form_page` action, nested under the model's param key.          |
| `catalyst_run_bulk(Invoice, :approve_all, [a, b])`              | Submits a bulk action for those records. Takes `params:` for a form modal.                               |
| `catalyst_open(invoice, :reject)`                               | Opens the action's modal or form page without submitting. Returns its `title`, `text` and `field_names`. |

| Matcher                                              | Passes when                                                                                           |
| ---------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| `succeed`                                            | The action ran and no record failed.                                                                  |
| `fail_with("message")`                               | The action failed with that message. Part of the message or a regular expression works.               |
| `fail_for(record)`                                   | A bulk action failed for that record. Add `.with_message("...")` to check its message.                |
| `expect(invoice).to offer_action(:approve)`          | The index row or the show page offers the action: permission, policy scope and `display_if` combined. |
| `expect(invoice).to offer_action(:approve).to(user)` | The same, as that user. This signs them in for the rest of the example.                               |

Things to know:

- **An action hidden by `display_if` is denied.** `catalyst_run` on such a record does not run the action. Use `offer_action` to assert when an action is shown.
- **Failure messages** are the exception's message, or the returned record's `errors.full_messages`. A bulk action raising `ActiveRecord::RecordInvalid` reports `"Validation failed: ..."`.
- `offer_action` covers edit, destroy and member custom actions.
- A param that is not a `form_field` of the action raises an `ArgumentError`, as do params for an action without a form.

### Access

`"catalyst access"` states what a role may do with a model. It makes one request for every action the model declares and expects the listed ones to go through and **every other one to be denied**, so an action added later is covered without touching the spec.

```ruby
RSpec.describe "Invoice access", type: :request do
  context "as an accountant" do
    it_behaves_like "catalyst access", Invoice, allowed: %i[index show approve]
  end

  context "as a role from your seeds" do
    it_behaves_like "catalyst access", Invoice, allowed: %i[index show], role: -> { Catalyst::Role.find_by!(name: "Auditor") }
  end
end
```

| Option     | Example                                | Notes                                                                       |
| ---------- | -------------------------------------- | --------------------------------------------------------------------------- |
| `allowed:` | `%i[index show]`, `:all`, `[]`         | `:new` covers create and `:edit` covers update, as on the permissions page. |
| `role:`    | `-> { create(:ct_role, :accountant) }` | The role under test. Without it the role is built from `allowed:`.          |
| `skip:`    | `skip: %i[sync_with_bank]`             | Actions to leave out, for example one that calls an external service.       |

It needs a factory for the model (or `catalyst_record_for`, as for the page checks) and builds the user with your `user` factory.

For single checks, and for policy scopes, use the matchers:

```ruby
it "lets an employee see only their own requests" do
  employee = create(:user, ct_role: catalyst_role(LeaveRequest => {index: :user_only, show: :user_only}))
  own = create(:leave_request, user: employee)
  other = create(:leave_request)

  expect(catalyst_index(LeaveRequest, as: employee)).to list_records(own)
  expect(employee).to be_allowed_to(:show, own)
  expect(employee).not_to be_allowed_to(:show, other)
end
```

| Matcher / helper                                | What it tells you                                                                                  |
| ----------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `expect(user).to be_allowed_to(:edit, invoice)` | The action's request went through for that user. Pass the model for a collection action.           |
| `expect(result).to be_denied`                   | A helper result or a `response` was sent to the access-denied page, or got a 403.                  |
| `catalyst_access(invoice, :edit)`               | `:allowed`, `:denied`, `:not_found` (outside the policy scope), `:unauthenticated` or `:error` (a 5xx response). Takes `as:`. |

Things to know:

- **An allowed request really runs.** Checking `:destroy` deletes the record, and an allowed custom action runs its block (with no form input). A denied request never reaches the action.
- `"catalyst access"` and `"catalyst pages render"` ignore the checked action's `display_if`, as your factory's record may be in another state. `catalyst_access` and `be_allowed_to` apply it.
- **A server error is neither allowed nor denied.** The shared example and `be_allowed_to`, including `not_to be_allowed_to`, fail when the action raises.
- Built-in endpoints (export, mentions) are not checked.
- An undeclared action in `allowed:` or `skip:` raises an `ArgumentError`.

### Forms

`catalyst_create` and `catalyst_update` submit the new and edit forms. Name attributes as the `form_field`s in `new` and `edit`; a form that fails validation is rendered again with a 200, so the result reads the errors the page shows.

```ruby
it "creates an invoice with its lines" do
  catalyst_sign_in
  customer = create(:customer)

  result = catalyst_create(Invoice, customer_id: customer.id, due_on: "2026-04-30",
    invoice_lines: [{description: "Hosting", amount: 900}])

  expect(result).to create_record(Invoice).with(customer: customer)
  expect(result.record.invoice_lines.count).to eq(1)
end

it "needs a customer" do
  catalyst_sign_in

  expect(catalyst_create(Invoice, due_on: "2026-04-30")).to have_validation_error(:customer_id, "must exist")
end
```

| Helper                                 | What it does                                                                                    |
| -------------------------------------- | ----------------------------------------------------------------------------------------------- |
| `catalyst_create(Invoice, attributes)` | Submits the new form. The result has the created `record`, `error_messages` and the `response`. |
| `catalyst_update(invoice, attributes)` | Submits the edit form. `result.record` is the reloaded record.                                  |
| `catalyst_form(Invoice, :new)`         | Opens the new form, to check which fields it renders.                                           |
| `catalyst_form(invoice)`               | Opens the record's edit form. Takes `as:` and query `params:`.                                  |

| Matcher                                           | Passes when                                                            |
| ------------------------------------------------- | ---------------------------------------------------------------------- |
| `create_record(Invoice)`                          | A record was created. Add `.with(total: 900)` to check its attributes. |
| `succeed`                                         | The form was saved. Use it for updates.                                |
| `have_validation_error(:email, "can't be blank")` | The form showed that error for the attribute. The message is optional. |
| `have_validation_error(:base, "…")`              | The form showed an error that starts with none of the model's attribute names. |
| `have_form_field(:discount)`                      | The form renders the field as a visible input.                         |
| `have_form_field(:discount).disabled` / `.hidden` | The field is rendered disabled, or as a hidden input.                  |

Things to know:

- **Nested fields** take the `nested_form_field` name and a list of rows: `invoice_lines: [{description: "Hosting"}]`. Pass `id:` to change a row and `_destroy: "1"` to remove one.
- **Attributes are strict.** A name that is not a `form_field` of the form raises an `ArgumentError`, because the request would send a field the user cannot fill in. Forms that declare no fields, dynamic forms, and forms with a dynamic section accept any name.
- A **progressive form** is submitted as its last step with all attributes at once. Moving between steps is not covered.
- A `belongs_to` error such as "User must exist" is found under the form field's name, `:user_id`.

### Show pages

`catalyst_show` opens a record's show page, or one of its tabs.

```ruby
it "shows the payments of a paid invoice" do
  catalyst_sign_in
  invoice = create(:invoice, :paid)

  show = catalyst_show(invoice)
  expect(show).to have_field(:status).with_value("PAID")
  expect(show).to have_tab(:payments)

  expect(catalyst_show(invoice, tab: :payments)).to list_records(invoice.payments)
end
```

| Matcher                                                        | Passes when                                                              |
| -------------------------------------------------------------- | ------------------------------------------------------------------------ |
| `have_field(:status)`                                          | The page shows the field. A field hidden by `display_if` does not match. |
| `have_field(:status).with_value("PAID")`                       | The field shows that text, as rendered. A regular expression works too.  |
| `have_tab(:payments)`                                          | The tab is shown for this record and user. The first tab is `:show`.     |
| `list_records`, `include_records`, `list_count`, `have_column` | On an association tab, the same matchers as for an index.                |

`catalyst_show(invoice, tab: :payments, as: accountant)` opens the page as that user. An undeclared field, tab or column raises an `ArgumentError`.

## Markup for your own selectors

The helpers read these attributes, and your own specs or scripts can use them too:

| Attribute            | Where                                                                                                              | Value                                                                                                  |
| -------------------- | ------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------ |
| `data-ct-record-id`  | Each row of an index or association table, and each card of a card or kanban index                                  | The record's id                                                                                        |
| `data-ct-field-name` | Each table header and cell, each card field, each show page field, and the wrapper of each form field (nested form fields included) | The name declared in the `catalyst` block                                                              |
| `data-ct-field-type` | The same elements                                                                                                  | The `field_type` of a column or show field (`string` when not given); the `input_type` of a form field |

```ruby
expect(page).to have_css("tr[data-ct-record-id='#{invoice.id}'] td[data-ct-field-name='status']", text: "Paid")
expect(page).to have_css(".card-info[data-ct-field-name='status']", text: "Paid")
expect(page).to have_css("form [data-ct-field-name='discount'][data-ct-field-type='decimal']")
```

A show page also renders the forms of its modal actions, so scope a show page selector to `.card-info`.

## Related

- [Roles](../access-control/roles.md)
- [Custom actions](../actions/custom-actions.md)
- [Filters](../filters-search/filters.md)
