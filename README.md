# Catalyst

An admin gem for Ruby on Rails application. Get your admin panel setup running quickly.

## Features

Describe your admin in Ruby, next to your models, and Catalyst builds the pages. Everything below is included in the gem. Some features need a generator or a setting to turn them on.

**Pages and data**

- [Table, card, kanban and calendar views](https://docs.catalyst.betterplatforms.net/docs/views/index-page), with [saved views](https://docs.catalyst.betterplatforms.net/docs/filters-search/saved-views) for each user
- [Show pages](https://docs.catalyst.betterplatforms.net/docs/views/show-page) with tabs, sections and associated records
- [Forms](https://docs.catalyst.betterplatforms.net/docs/fields/form-fields) with [conditional](https://docs.catalyst.betterplatforms.net/docs/fields/conditional-fields) and [nested](https://docs.catalyst.betterplatforms.net/docs/views/nested-form-fields) fields, [multi-step forms](https://docs.catalyst.betterplatforms.net/docs/actions/progressive-form) and [inline editing](https://docs.catalyst.betterplatforms.net/docs/fields/inline-edit)
- [Filters](https://docs.catalyst.betterplatforms.net/docs/filters-search/filters), [AND / OR conditions](https://docs.catalyst.betterplatforms.net/docs/filters-search/advanced-filters) and [global search](https://docs.catalyst.betterplatforms.net/docs/filters-search/global-search) with Cmd/Ctrl + K
- [CSV and Excel import](https://docs.catalyst.betterplatforms.net/docs/actions/importer) and export
- [Dashboards](https://docs.catalyst.betterplatforms.net/docs/features/dashboards) with metric cards, charts and tables

**Actions and workflows**

- [Custom actions](https://docs.catalyst.betterplatforms.net/docs/actions/custom-actions) and [bulk actions](https://docs.catalyst.betterplatforms.net/docs/actions/bulk-actions), as buttons, modals, forms or pages
- [State machines](https://docs.catalyst.betterplatforms.net/docs/actions/state-machines) that add their own buttons, bulk actions and filter
- [Comments with @mentions](https://docs.catalyst.betterplatforms.net/docs/features/comments-mentions)
- [Email](https://docs.catalyst.betterplatforms.net/docs/features/email), [incoming webhooks](https://docs.catalyst.betterplatforms.net/docs/features/webhooks) and [cron jobs](https://docs.catalyst.betterplatforms.net/docs/features/cron-jobs), each with logs

**Access and history**

- [Roles and permissions](https://docs.catalyst.betterplatforms.net/docs/access-control/roles) that admins edit in the panel, with access closed by default
- [Password and one-time passcode sign-in](https://docs.catalyst.betterplatforms.net/docs/access-control/authentication-otp)
- [Change history](https://docs.catalyst.betterplatforms.net/docs/features/record-history) that shows [which action made each change](https://docs.catalyst.betterplatforms.net/docs/features/auditing)

**AI and mobile**

- [MCP server](https://docs.catalyst.betterplatforms.net/docs/features/mcp-server), so AI clients such as Claude and Cursor can use your admin with the signed-in user's permissions
- [Catalyst AI](https://docs.catalyst.betterplatforms.net/docs/features/catalyst-ai), an optional chat assistant that asks before it changes data
- [iOS and Android apps](https://docs.catalyst.betterplatforms.net/docs/features/mobile-app) generated from your admin panel with Hotwire Native

**For developers**

- [Specs](https://docs.catalyst.betterplatforms.net/docs/getting-started/testing) that check every admin definition and open every page
- [Runtime settings](https://docs.catalyst.betterplatforms.net/docs/features/platform-settings) and [translations](https://docs.catalyst.betterplatforms.net/docs/customization/translations) that admins can edit
- [Generators](https://docs.catalyst.betterplatforms.net/docs/reference/generators) for each optional feature, and a [GraphQL API setup](https://docs.catalyst.betterplatforms.net/docs/graphql)

## Installation

Add these lines to your application's Gemfile:

```ruby
gem "better-platforms-catalyst"
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install better-platforms-catalyst

## Usage

Install the gem

    $ rails g catalyst:install

## Documentation

You can find more detailed documentation [here](https://docs.catalyst.betterplatforms.net/)

## Demo

For demo check [here](https://demo.betterplatforms.net/users/sign_in)
For demo repo check [here](https://github.com/commutatus/cm-admin-panel-demo)

## Development

After checking out the repo, run `bin/setup` to install dependencies. Tests live in `feature-app/spec` — run `bundle exec rspec` from the `feature-app` directory. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`.

Any markdown inside `docs-site/docs/` folder will be auto added in the Catalyst docs site.

## Deployment

To release a new version of the Gem you can use Github Actions.

Go to Actions tab in your repository and click on `Bump Gem` workflow.
You will see `Run workflow` button click on it and choose `Bump Type`, then click `Run Workflow` and it will bump the version of the gem and push the changes to the repository.

## Contributing

Bug reports and pull requests are welcome on [GitHub](https://github.com/commutatus/catalyst).

## License

The gem is available as open source under the terms of the [Apache License 2.0](LICENSE). See [NOTICE](NOTICE) for attribution.
