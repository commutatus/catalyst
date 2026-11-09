# Error reporting

cm-admin reports the errors it rescues (a failing custom column helper, a failed import, an email that
could not be sent, and so on) through the Rails error reporter, `Rails.error`. Every report is sent with
`handled: true` and `source: "cm_admin"`, plus whatever context the call site has, such as the model,
field and record ID for a column helper or the request params for an export.

cm-admin's own code reports through `CmAdmin.report_error(error, **context)`, which adds that source. Use
`Rails.error` or your tracker directly in your app's code, so your errors aren't tagged as cm-admin's.

cm-admin does not depend on any particular error tracker. Your app decides where these reports go by
subscribing a tracker to `Rails.error`.

## Sentry

`sentry-rails` subscribes to `Rails.error` only when you ask it to. Add this line to your Sentry
initialiser:

```ruby
# config/initializers/sentry.rb
Sentry.init do |config|
  config.dsn = Rails.application.credentials.dig(:sentry, :dsn)
  config.rails.register_error_subscriber = true
end
```

`register_error_subscriber` defaults to `false` (sentry-rails 7.2), so without it cm-admin's errors are
not sent to Sentry. Reports with `handled: true` appear in Sentry as handled events, tagged with
`source: cm_admin`.

## Airbrake / Errbit

Nothing to do. The `airbrake` gem has no `Rails.error` integration, so cm-admin ships one: when
`Airbrake` is defined, cm-admin subscribes `CmAdmin::AirbrakeErrorSubscriber` to `Rails.error` after
your initialisers have run. It forwards only cm-admin's own reports (`source: "cm_admin"`) to
`Airbrake.notify`, along with their context. Errors Rails reports itself, such as unhandled request
exceptions, are left to Airbrake's own middleware, so they are not reported twice.

## Using both

An app with both Sentry and Airbrake sends cm-admin errors to both, as long as Sentry's
`register_error_subscriber` is on.

## Other trackers

Any object that responds to `report(error, handled:, severity:, context:, source:)` can subscribe:

```ruby
Rails.error.subscribe(MyTrackerSubscriber.new)
```

To handle only cm-admin's errors, check `source == "cm_admin"` in `report`.
