# Testing strategy for apps built on cm-admin

Status: proposal with a working prototype (`lib/cm_admin/testing/`, specs in `feature-app/spec/cm_admin/testing/`).

## Recommendation

Host apps should not rewrite cm-admin's integration tests, and unit tests alone cannot stand in for them. The cheap middle is two generic checks that cm-admin ships and every app adopts with one spec file:

1. **A config verifier** (`rake cm_admin:verify`, or the `"a valid cm_admin configuration"` shared example). It checks that every attribute, association, scope, helper and partial named in a `cm_admin` block exists. It needs no records and no browser: 32 models in 0.3 s in `feature-app`.
2. **A request-level smoke spec** (`"cm_admin pages render"`). It signs in an admin and GETs index, new, show, edit, history and every tab of every model, failing on a non-200, an access-denied redirect, or an error cm-admin swallowed. 133 pages in about 17 s, no Chrome.

On top of those, each app writes tests only for the code it owns: model rules, the services behind custom actions, permissions that differ by role, and GraphQL. Browser specs are kept for the few journeys that depend on app-specific JavaScript.

This does not guarantee the admin works. It removes the most common mechanical failures for near-zero per-app effort, and leaves a known, listed remainder (see [What stays untested](#what-stays-untested)).

## How cm-admin is tested today

`feature-app/spec/` has 90 spec files. About a quarter are Capybara/Selenium system specs and they hold roughly half of the examples; the rest are controller, model, unit and component specs. Every spec is written against a named demo model; none loops over the configured models.

| Area                                      | Main specs (under `feature-app/spec/cm_admin/`)                                               | Level                   |
| ----------------------------------------- | --------------------------------------------------------------------------------------------- | ----------------------- |
| Index, columns, hidden columns            | `demo_form_index_spec`, `page_views/hidden_by_default_columns_spec`                           | browser                 |
| Filters (all six types, `filter_with`)    | `filters/filter_functionality_spec`, `filters/filter_ui_spec`                                 | browser                 |
| Sort, page views                          | `sort/*`, `page_views/*`                                                                      | browser + unit          |
| Form inputs, nested and progressive forms | `demo_form_field_inputs_spec`, `demo_forms_spec`, `progressive_form_*`                        | browser + controller    |
| Show page, tabs, `display_if`             | `demo_form_show_page_spec`, `display_if_spec`                                                 | browser                 |
| Custom and bulk actions                   | `demo_form_actions_spec`, `demo_form_bulk_actions*`, `row_actions_*`                          | browser + controller    |
| Exports                                   | `export_spec`                                                                                 | browser                 |
| Roles and permissions, policy scopes      | `roles_and_permissions/*`, `demo_form_authorization_spec`, `leave_request_authorization_spec` | browser + controller    |
| Auth, OTP, API tokens, MCP                | `user_*_spec`, `otp_request_spec`, `api_token_spec`, `mcp/*`                                  | controller, model, unit |

Gaps in the engine's own suite, found by searching the specs for each feature (so approximate): imports (no spec opens the import form or posts a file), dashboards with charts and metric cards in a browser, association tabs (`cm_association_index`, `has_one` tabs), advanced filters, global search, kanban drag, and browser-level sign-in. These matter here because the strategy below relies on the engine covering engine behaviour.

## Where the boundary is

cm-admin's suite proves that a DSL feature works **when it is given valid inputs**. It cannot know whether a host app's inputs are valid. I looked at one host app, `commutatus/dre-api` (attaching `uddhava-console` and `bridge` was not permitted in this session, so the grounding is one app, not three):

- 55 models, 8,518 lines of DSL, on cm-admin 8.5.1 (the engine is at 9.2.6).
- 362 `helper_method:` references (134 distinct), 42 `filter_with:` scopes, 199 `display_if` lambdas, 58 custom actions, 97 tabs, 12 partials.
- 65 test files, of which 16 contain tests. No CI runs them.

What can only break in the host app, with what was found there:

| Class of break                                                          | Example from dre-api                                                                                                                                 | Caught by                                     |
| ----------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------- |
| Column or field names an attribute or method that is gone               | 826 of 1,422 field names are methods or delegates, not columns                                                                                       | verifier                                      |
| `helper_method` missing                                                 | 24 `*_option_for_select` helpers are generated from `ConstantType` rows (`custom_helper.rb:7`), so they do not exist on an unseeded database         | verifier (with seeds decided), smoke          |
| Filter scope with the wrong signature                                   | `listing.rb:57` uses `filter_with: :square_feet_range`; the scope requires two arguments (`app/models/listing.rb:235`) and cm-admin passes one value | verifier (probe)                              |
| Partial missing, tab pointing at a missing association                  | none found                                                                                                                                           | verifier                                      |
| Helper, method or `display_if` that raises at render time               | `Current.user.email.include?(...)` in `listing.rb:84`                                                                                                | smoke                                         |
| Policy or permission set-up                                             | roles are seeded, no policy scopes                                                                                                                   | smoke (admin only), app specs                 |
| Custom action bodies: jobs, Twilio, Salesforce, OpenAI                  | `unit.rb`, `contact.rb:83`                                                                                                                           | app service specs                             |
| Validations, callbacks, N+1s, GraphQL resolvers sharing the same scopes | `square_feet_range` is also called by `listing_type.rb:42` with three arguments                                                                      | app specs                                     |
| A cm-admin upgrade changing a contract                                  | 8.5.1 to 9.x                                                                                                                                         | verifier + smoke, rerun on the upgrade branch |

One engine behaviour shapes the design. A column or field that raises is rescued and rendered as "ERR: Contact Support" (`lib/cm_admin/view_helpers/field_display_helper.rb`), so **the page still returns 200**. A smoke test that only checks the status code would pass. The prototype subscribes to `Rails.error` and fails on any report.

## Can config-level unit tests replace integration tests?

No, but they replace the part that is expensive to write by hand. What the verifier proves and does not:

| It proves                                                                                                                        | It cannot prove                                                                       |
| -------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| Every referenced attribute, association, helper, partial and scope exists                                                        | That a helper or method returns something sensible, or does not raise for some record |
| Filter and named scopes accept cm-admin's arguments and produce valid SQL (it calls them; Rails does not expose a scope's arity) | That the filter returns the right rows                                                |
| `display_if` lambdas take one argument                                                                                           | That the lambda is correct, or safe when `Current.user` is nil                        |
| Select fields and filters have a source of options                                                                               | Anything about Stimulus, Turbo, modals, date pickers or file uploads                  |
| Models with a history action have `versions`                                                                                     | What a custom action's block does when submitted                                      |

The smoke spec closes part of the right-hand column (render-time errors, permission wiring for an admin). JavaScript behaviour stays with cm-admin's browser suite, on the argument that the host app does not change it. That argument fails where an app ships its own JS (dre-api has `custom.js`, 287 lines), which is what the app's few browser specs are for.

## What the prototype found

Running both checks against `feature-app` and the engine's own models:

- `CmPrompt`'s category filter targets `category_ids`, which is not a column and has no `filter_with`. Applying it raises `PG::UndefinedColumn` (confirmed).
- Six models offered the default History action without `has_paper_trail`, and the page returned 500 (confirmed for `Job`, `CtFileExport`, `DemoFormDefault`, `DemoFormDefaultFilterWith`). Fixed in #1868: the action now only exists on models with PaperTrail.
- `CmSupportTicket` references helpers, a scope and a `Task` model that only exist on the Bridge platform.

A mutation check (making a host helper raise) failed the show page but **passed the index page**, because the table was empty and no column rendered. The helper now creates a record before every page. This is why factories are part of the design and not optional.

Not yet handled: custom action and bulk action submissions, dashboards, exports, imports, and forms whose fields depend on query parameters. Models that delegate through `method_missing` will need an `ignore:` entry.

## Design

| Piece                                                                                                                            | Adoption in a host app        | Cost per app               | Catches                                                              |
| -------------------------------------------------------------------------------------------------------------------------------- | ----------------------------- | -------------------------- | -------------------------------------------------------------------- |
| `cm_admin:verify` rake task                                                                                                      | add to CI                     | none; triage the first run | broken references, scope signatures                                  |
| `it_behaves_like "a valid cm_admin configuration", ignore: [...]`                                                                | one line                      | same                       | same, one example per model                                          |
| `it_behaves_like "cm_admin pages render", skip: [...]`                                                                           | one file, see below           | a factory per model        | render-time errors, swallowed errors, missing permissions            |
| `CmAdmin::Testing.grant_full_access(role)`                                                                                       | used by the smoke spec        | none                       | replaces hand-kept permission lists                                  |
| Factory convention: one factory named after each model, valid with no arguments                                                  | `FactoryBot.lint` in CI       | the main per-app cost      | invalid factories, and it documents each model's minimum valid state |
| Proposed, not built: `cm_admin_custom_action(record, :name, params)` and `with_cm_permissions(model => actions)` request helpers | per action or role under test | a few lines each           | custom action wiring, role differences                               |

```ruby
# spec/cm_admin_spec.rb — the whole adoption
require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "cm-admin", type: :request do
  it_behaves_like "a valid cm_admin configuration"
  it_behaves_like "cm_admin pages render"
end
```

The smoke example signs in a user whose role has every permission, using the app's user factory. An app overrides that, or the record each page opens, by defining `cm_admin_user` or `cm_admin_record_for(cm_model)` in the same group. Anything a model needs in order to be created belongs in its factory, so the spec file never grows per model.

An auto-generated spec file per model was considered and rejected: generated files drift and get edited. A shared example that reads the live configuration has nothing to regenerate. Rendering in a browser was rejected for the smoke layer on cost: the request level is roughly 0.1 s per page.

## Recommended pyramid for a host app

| Layer            | Lives in       | Contents                                                                                                                                                                                                                  |
| ---------------- | -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0. Static        | app CI         | `cm_admin:verify`, `zeitwerk:check`, `FactoryBot.lint`                                                                                                                                                                    |
| 1. Smoke         | app, one file  | every cm-admin page renders for an admin                                                                                                                                                                                  |
| 2. App logic     | app            | model validations, callbacks and the scopes filters use; services and jobs called by custom actions (external calls stubbed); permission specs only where roles differ; GraphQL request specs for resolvers and mutations |
| 3. Browser       | app, 3–5 specs | journeys that depend on the app's own JS or partials                                                                                                                                                                      |
| Engine behaviour | cm-admin       | filters, sort, page views, form widgets, exports, Turbo — and the gaps listed above should be closed here                                                                                                                 |

### What stays untested

Deliberately: cm-admin's own UI behaviour in each app, non-admin roles on every page, correctness of filter results, and custom action side effects beyond the service specs. An app that needs any of these writes a targeted spec.

## Open decisions

1. **Version skew.** Host apps on 8.x cannot use this until they upgrade. Either backport `lib/cm_admin/testing/` to 8.5 or make the upgrade step one of the playbook. Backport compatibility is untested.
2. **Seeds.** Apps like dre-api define helpers and scopes from database rows. The playbook needs one rule: load the reference seeds in the test database, or stop generating methods from data.
3. **Engine fixes.** The two remaining findings above (`CmPrompt`, `CmSupportTicket`) should be fixed or the checks made to skip them; today they are on an ignore list in `host_app_spec.rb`.
4. **Second and third host app.** Run the verifier against `uddhava-console` and `bridge` before the playbook is finalised; one app is thin evidence for the false-positive rate.
