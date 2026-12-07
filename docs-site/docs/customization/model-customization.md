---
title: Model Customisation
sidebar_label: 🪝 Model Hooks
description: "Override Catalyst model behavior in your app with Catalyst::Customisation:: concerns instead of monkey-patching."
sidebar_position: 5
doc_type: guide
---

# Model Customisation

Catalyst models ship per-model customisation concerns under `Catalyst::Customisation::`. Each concern defines the model's overridable hooks as no-op defaults, and the gem's fixed behavior lives in the model itself. Override a hook by adding a file at the same path in your app — your file replaces the gem's default.

## Quick example

Mark the sign-in channel as verified when an OTP is verified:

```ruby
# app/models/concerns/catalyst/customisation/otp_request.rb (in your app)
module Catalyst
  module Customisation::OtpRequest
    def after_verified
      user&.mark_channel_verified(delivery_channel)
    end
  end
end
```

Your file replaces the gem's default wholesale, so start from the default's structure and keep every hook defined — the gem's model calls each hook directly. The hook runs on the verified `Catalyst::OtpRequest` record, so `user`, `email` and `delivery_channel` are available on `self`.

## Available hooks

| Model        | Concern                                | Hook                                          | Called when                                                            |
| ------------ | -------------------------------------- | --------------------------------------------- | ---------------------------------------------------------------------- |
| `OtpRequest` | `Catalyst::Customisation::OtpRequest`  | `after_verified`                              | An OTP request is successfully verified                                |
| `EmailLog`   | `Catalyst::Customisation::EmailLog`    | `after_recipient_status_update(email:, new_status:)` | A recipient's delivery status transitions (e.g. `delivered`, `hard_bounce`) |
| `WebhookEvent` | `Catalyst::Customisation::WebhookEvent` | `perform_host_processing`                   | `process!` runs, after gem-managed processing                          |
| `Comment`    | `Catalyst::Customisation::Comment`     | `notify_comment_created`                      | A comment is created                                                   |
| `UserMention` | `Catalyst::Customisation::UserMention` | `send_email_to_mentioned_user`                | A mention is created — the default sends the notification email        |

Hooks fire only on the gem's own code paths — writes your app makes directly to these records bypass them.

## Recipes

### Mark a channel verified after OTP sign-in

The quick example above is the full recipe: override `after_verified` and call your own user method. It runs for both user-keyed and email-keyed verification, and is skipped when verification fails.

### React to bounced emails

```ruby
# app/models/concerns/catalyst/customisation/email_log.rb (in your app)
module Catalyst
  module Customisation::EmailLog
    def after_recipient_status_update(email:, new_status:)
      return unless %w[hard_bounce undeliverable failed].include?(new_status)

      owner = Catalyst.config.user_class.find_by(email: email)
      owner&.mark_email_bounced
    end
  end
end
```

The hook fires once per recipient whose status actually transitions — rejected transitions (per the delivery status state machine) and non-matching recipients do not fire it.

### Add app-specific webhook processing

```ruby
# app/models/concerns/catalyst/customisation/webhook_event.rb (in your app)
module Catalyst
  module Customisation::WebhookEvent
    def perform_host_processing
      MyStripeSync.new.process(payload)
    end
  end
end
```

See [Webhooks](../features/webhooks.md) for the full processing flow.

## Related

- [Authentication & OTP](../access-control/authentication-otp.md)
- [Webhooks](../features/webhooks.md)
- [Configuration](./configuration.md)
