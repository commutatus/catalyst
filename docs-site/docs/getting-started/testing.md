---
title: Testing Your App
sidebar_label: 🧪 Testing Your App
description: Check every cm-admin model definition and render every admin page from one spec.
sidebar_position: 4
---

# Testing Your App

One spec checks every `cm_admin` block in your app and opens every admin page. cm-admin's own suite already tests the engine, so you only test your model definitions and the code your app owns.

## 1. Add the spec

```ruby
# spec/cm_admin_spec.rb
require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "cm-admin", type: :request do
  it_behaves_like "valid cm_admin model definitions"
  it_behaves_like "cm_admin pages render"
end
```

- **`valid cm_admin model definitions`** checks that every attribute, association, helper, partial and scope a `cm_admin` block names exists, and calls each `filter_with` scope to check its arguments.
- **`cm_admin pages render`** signs in a full-access user and opens every index, new, show, edit and tab page. It also fails on fields that show **ERR: Contact Support**, which still return 200.

It needs `rspec-rails`, `factory_bot_rails`, and a `user` and `cm_role` factory.

### Stylesheets

Request specs need no CSS build, no Node and no change to `config/environments/test.rb`. When `app/assets/builds` has no cm-admin CSS, `cm_admin/testing/rspec` renders an HTML comment in place of the cm-admin stylesheet tags, so pages still return 200.

System specs run a real browser, so they need the styles. Build them before the run, in CI too:

```bash
bin/rails cm_admin:scss:build   # or assets:precompile, which runs it
```

Once the CSS is built, the stylesheet tags render as usual. If other specs open admin pages, put `require "cm_admin/testing/rspec"` in `rails_helper.rb` so they get the same behaviour when run on their own.

## 2. Add a factory per model

Name each factory after its model, and make `FactoryBot.create(:invoice)` work with no arguments. Put whatever a model needs to be created in its factory, not in the spec. A model with no factory shows as pending.

## 3. Run it in CI

`bundle exec rspec` runs both checks. `bin/rails cm_admin:verify` checks the model definitions alone, without factories.

## Options

| Option                          | Example                                                                           |
| ------------------------------- | --------------------------------------------------------------------------------- |
| Accept a reported problem       | `ignore: [/\AInvoice action :index/]`                                             |
| Don't call filter scopes        | `probe: false`                                                                    |
| Don't open some models or pages | `skip: ["Invoice", "Payment#edit"]`                                               |
| Change the user or record       | Define `cm_admin_user` or `cm_admin_record_for(cm_model)` above `it_behaves_like` |

## What to test by hand

- **Filter scopes:** call them as cm-admin does, `Invoice.issued_between("2026-03-01 to 2026-03-31")`.
- **Custom actions:** keep the block to a service call and test the service.
- **Roles:** only where roles see different things. Call `cm_role.cm_permissions.reset` after `update_permissions`, or the request still sees the old permissions.
- Models, jobs, mailers and GraphQL get ordinary specs. Don't test cm-admin's own UI.

## Related

- [CSS bundler](../customization/css-bundler.md)
- [Roles](../access-control/roles.md)
- [Custom actions](../actions/custom-actions.md)
- [Filters](../filters-search/filters.md)
