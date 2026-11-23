---
title: Error Reporting
sidebar_label: 🚨 Error Reporting
description: How Catalyst reports the errors it rescues to Airbrake, Errbit or Sentry.
sidebar_position: 12
---

# Error Reporting

Catalyst reports the errors it rescues through `Rails.error` with `source: "catalyst"`. Inside Catalyst code, report errors with `Catalyst.report_error`.

## Quick example

```ruby
Catalyst.report_error(error, **context)
```

## Options

| Error tracker     | Setup                                                                                                                                                  |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Airbrake / Errbit | Nothing to do. When the `airbrake` gem is loaded, Catalyst forwards its errors to `Airbrake.notify`.                                                   |
| Sentry            | Set `config.rails.register_error_subscriber = true` in your Sentry initializer. It defaults to `false`, and without it Catalyst's errors are not sent. |

## Related

- [Configuration](../customization/configuration.md)
