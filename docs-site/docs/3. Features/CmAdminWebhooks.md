# Webhook Logging in CM Admin 🔔

## Overview

CM Admin provides a base `WebhooksController` that handles incoming webhook requests with automatic logging, error handling, and a debug UI. Vendor-specific webhook controllers inherit from this base class and override the methods they need.

## Configuration

### Enabling Webhook Logging

By default, webhook logging is disabled. To enable it, add the following to your initializer:

```ruby
CmAdmin.config.enable_webhook_logging = true
```

When enabled, all incoming webhook requests processed through `CmAdmin::WebhooksController` subclasses will be logged in the `cm_webhook_logs` table with source, event type, payload, status, and error information.

### Postmark Webhook Credentials

For the built-in Postmark webhook integration, configure the HTTP Basic Auth credentials:

```ruby
CmAdmin.config.postmark_webhook_username = 'your_username'
CmAdmin.config.postmark_webhook_password = 'your_password'
```

### Setting Up the Database Table

Run the generator to create the migration:

```bash
rails g cm_admin:add_webhook_logs
rails db:migrate
```

## Usage

### Base Controller

`CmAdmin::WebhooksController` provides the shared flow for all webhook endpoints:

1. **Logs** the incoming webhook (if `enable_webhook_logging` is enabled)
2. **Processes** the webhook via the subclass's `process_webhook` method
3. **Updates** the log status to `processed` on success or `failed` on error

#### Methods to Override

| Method | Required | Description |
| --- | --- | --- |
| `webhook_source` | ✅ Yes | Returns a string identifying the webhook source (e.g. `'postmark'`) |
| `process_webhook` | ✅ Yes | Processes the webhook payload (e.g. enqueues a background job) |
| `webhook_payload` | Recommended | Returns the permitted params hash to store. Defaults to `params.permit!.to_h` — override to restrict stored fields |
| `webhook_event_type` | Optional | Returns the event type string. Defaults to `params[:event_type]` |
| `webhook_external_id` | Optional | Returns the external ID for deduplication. Defaults to `nil` |

### Example: Custom Webhook Controller

```ruby
module CmAdmin
  class StripeWebhooksController < WebhooksController
    before_action :authenticate_webhook

    private

    def webhook_source
      'stripe'
    end

    def webhook_event_type
      params[:type]
    end

    def webhook_external_id
      request.headers['Stripe-Idempotency-Key']
    end

    def webhook_payload
      params.permit(:type, :id, data: {}).to_h
    end

    def process_webhook
      ProcessStripeWebhookJob.perform_later(webhook_payload)
    end

    def authenticate_webhook
      # Your authentication logic here
    end
  end
end
```

### Routing

Webhook endpoints are namespaced under `webhooks`:

```ruby
# config/routes.rb (inside CmAdmin::Engine.routes.draw)
namespace :webhooks do
  post 'postmark', to: 'postmark_webhooks#create'
  post 'stripe', to: 'stripe_webhooks#create'
end
```

### Built-in Postmark Integration

CM Admin includes a `PostmarkWebhooksController` that inherits from `WebhooksController`. It:

- Authenticates using HTTP Basic Auth with configured credentials
- Validates the presence of `MessageID` and `RecordType` parameters
- Enqueues `ProcessPostmarkWebhookJob` with the permitted payload
- Extracts `MessageID` as the external ID for deduplication

The route is available at `POST /cm_admin/webhooks/postmark`.

## Webhook Log Model

The `CmWebhookLog` model stores the following fields:

| Field | Type | Description |
| --- | --- | --- |
| `source` | string | Webhook source identifier (e.g. `'postmark'`) |
| `event_type` | string | Event type from the webhook payload |
| `payload` | jsonb | Full webhook payload |
| `status` | integer | `received` (0), `processed` (1), or `failed` (2) |
| `external_id` | string | External ID for deduplication |
| `error_message` | text | Error message if processing failed |
| `processed_at` | datetime | When the webhook was processed |
| `record` | polymorphic | Optional associated record |

A unique composite index on `[:source, :external_id]` prevents duplicate webhook processing at the database level.

## Admin UI

When webhook logging is enabled, a **Webhook Logs** section appears in the CM Admin sidebar with:

- **Index view** — filterable by search, status, source, and created date
- **Show view** — detailed view with payload, error information, and processing timestamps
- **Status badges** — color-coded: blue (received), green (processed), red (failed)
