# Catalyst

An admin gem for Ruby on Rails application. Get your admin panel setup running quickly.

## Installation

Add these lines to your application's Gemfile:

```ruby
gem "better-platforms-catalyst", source: "https://gems.betterplatforms.dev"
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install catalyst --source https://gems.betterplatforms.dev

## Usage

Install the gem

    $ rails g catalyst:install

## Customisation

Override Catalyst model behavior from your app with `Catalyst::Customisation::` concerns instead of monkey-patching gem models — for example, run your own logic when an OTP is verified:

```ruby
Rails.application.config.to_prepare do
  Catalyst::Customisation::OtpRequest.class_eval do
    def after_verified
      user&.mark_channel_verified(delivery_channel)
    end
  end
end
```

See [Model Customisation](https://docs.catalyst.commutatus.com/docs/customization/model-customization) for all available hooks.

## Documentation

You can find more detailed documentation [here](https://docs.catalyst.commutatus.com/)

## Demo

For demo check [here](http://cm-admin.labs.commutatus.com)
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

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
