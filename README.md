# Catalyst

An admin gem for Ruby on Rails application. Get your admin panel setup running quickly.

## Installation

New app:

```bash
rails new myapp -d postgresql -m https://docs.catalyst.betterplatforms.net/template.rb
```

Existing app:

```bash
bin/rails app:template LOCATION=https://docs.catalyst.betterplatforms.net/template.rb
```

Both set up sign-in, roles, an admin user and a Users page. To set up each part yourself, see [Installation](https://docs.catalyst.betterplatforms.net/docs/getting-started/installation).

Using a coding agent? Give it [this prompt](https://docs.catalyst.betterplatforms.net/docs/getting-started/agents).

## Documentation

You can find more detailed documentation [here](https://docs.catalyst.betterplatforms.net/)

## Demo

For demo check [here](https://demo.betterplatforms.net/users/sign_in)

## Development

After checking out the repo, run `bin/setup` to install dependencies. Tests live in `feature-app/spec` and `spec` — run `bundle exec rspec spec ../spec` from the `feature-app` directory. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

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
