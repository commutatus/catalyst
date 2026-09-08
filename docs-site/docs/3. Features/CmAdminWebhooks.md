# Webhook Logging in CM Admin

## Overview

CM Admin provides a base `WebhooksController` that handles incoming webhook requests with automatic logging, async processing, and a debug UI. Vendor-specific webhook controllers inherit from this base class and override the methods they need.

## Configuration

### Enabling Webhook Logging

By default, webhook logging is disabled. To enable it, add the following to your initializer:

```ruby
CmAdmin.config.enable_webhook_logging = true
```

When enabled, all incoming webhook requests processed through `CmAdmin::WebhooksController` subclasses will be logged in the `cm_webhook_events` table with service, event type, payload, status, and error information.

### Postmark Webhook Credentials

For the built-in Postmark webhook integration, configure the HTTP Basic Auth credentials:

```ruby
CmAdmin.config.postmark_webhook_username = 'your_username'
CmAdmin.config.postmark_webhook_password = 'your_password'
```

### Setting Up the Database Table

Run the generator to create the migration:

```bash
rails g cm_admin:add_webhook_events
rails db:migrate
```

### Host App Services

The gem defines `cm_service` for gem-managed services (e.g. `postmark`). Host apps can define their own `host_service` enum for their own webhook sources:

```ruby
# config/initializers/zcm_admin.rb
Rails.application.reloader.to_prepare do
  CmWebhookEvent.class_eval do
    enum :host_service, { chatgpt: 0, gemini: 1, gemini_batch: 2 }
  end
end
```

Integer values are scoped per-column — `cm_service` and `host_service` are independent and may use overlapping integers (e.g. `cm_service: 0 = postmark`, `host_service: 0 = chatgpt`).

## Usage

### Base Controller

`CmAdmin::WebhooksController` provides the shared flow for all webhook endpoints:

1. **Logs** the incoming webhook (if `enable_webhook_logging` is enabled)
2. **Enqueues** `ProcessWebhookEventJob` for gem-managed (`cm_service`) events only
3. Returns `200 OK` immediately

For gem-managed services, the job calls `event.process!` which:
- Dispatches to `process_#{cm_service}_event` (e.g. `process_postmark_event`)
- Updates status to `processed` on success or `failed` on error

For host-service and log-only events, the gem does **not** enqueue the processing job. The event stays at `received` and the host app is responsible for updating the status to `processed` or `failed` after its own processing completes.

#### Methods to Override

| Method | Required | Description |
| --- | --- | --- |
| `webhook_cm_service` | For gem services | Returns the cm_service symbol (e.g. `:postmark`). Defaults to `nil`. |
| `webhook_host_service` | For host services | Returns the host_service symbol (e.g. `:chatgpt`). Defaults to `nil`. |
| `webhook_event_type` | Yes | Returns the event type string. Defaults to `params[:event_type]`. |
| `webhook_payload` | Recommended | Returns the permitted params hash to store. Defaults to `params.permit!.to_h` — override to restrict stored fields. |
| `webhook_event_id` | Optional | Returns the external ID for deduplication. Defaults to `nil`. |
| `webhook_eventable` | Optional | Returns the associated record (polymorphic). Defaults to `nil`. |
| `find_existing_webhook_event` | Optional | Override to find an existing event instead of creating a new one. Used by host apps that pre-create events before calling external services. Returns `CmWebhookEvent` or `nil`. |

At least one of `webhook_cm_service` or `webhook_host_service` should be set (unless the event is log-only with no service).

### Example: Custom Webhook Controller

```ruby
module CmAdmin
  class StripeWebhooksController < WebhooksController
    before_action :authenticate_webhook

    private

    def webhook_host_service
      :stripe
    end

    def webhook_event_type
      params[:type]
    end

    def webhook_event_id
      request.headers['Stripe-Idempotency-Key']
    end

    def webhook_payload
      params.permit(:type, :id, data: {}).to_h
    end

    def authenticate_webhook
      # Your authentication logic here
    end
  end
end
```

### Pre-create Pattern (Host App)

Some host apps pre-create webhook events before calling external services, embedding the event ID in the callback URL. Override `find_existing_webhook_event` to support this:

```ruby
module CmAdmin
  class BrightDataWebhooksController < WebhooksController
    private

    def find_existing_webhook_event
      ::CmWebhookEvent.find_by(event_id: params[:event_id])
    end

    def webhook_host_service
      :chatgpt
    end

    def webhook_event_type
      'BrightData'
    end
  end
end
```

### Routing

Webhook endpoints are namespaced under `webhooks`:

```ruby
# config/routes.rb (inside CmAdmin::Engine.routes.draw)
scope :webhooks do
  post 'postmark', to: 'postmark_webhooks#create', as: :postmark_webhook
end
```

Host apps can add their own routes in the host app's routes file:

```ruby
# config/routes.rb (host app)
post '/webhook/bright_data/:event_id', to: 'cm_admin/bright_data_webhooks#create'
```

### Built-in Postmark Integration

CM Admin includes a `PostmarkWebhooksController` that inherits from `WebhooksController`. It:

- Authenticates using HTTP Basic Auth with configured credentials
- Validates the presence of `RecordType` parameter
- Sets `cm_service` to `:postmark`
- Extracts `MessageID` as the event ID for deduplication
- Links to the associated `CmEmailLog` via polymorphic `eventable`

The route is available at `POST /cm_admin/webhooks/postmark`.

## CmWebhookEvent Model

The `CmWebhookEvent` model stores the following fields:

| Field | Type | Description |
| --- | --- | --- |
| `cm_service` | integer (enum) | Gem-managed service (e.g. `postmark: 0`) |
| `host_service` | integer (enum) | Host-app service — defined by host app |
| `event_type` | string | Event type from the webhook payload (required) |
| `payload` | jsonb | Full webhook payload (required) |
| `status` | integer (enum) | `received` (0), `processed` (1), or `failed` (2) |
| `event_id` | string | External ID for deduplication |
| `error_message` | text | Error message if processing failed |
| `processed_at` | datetime | When the webhook was processed |
| `eventable` | polymorphic | Optional associated record |

Unique composite indexes on `[:cm_service, :event_id, :event_type]` and `[:host_service, :event_id, :event_type]` prevent duplicate webhook processing (when `event_id` is present).

### Processing Dispatch

The gem only processes events with `cm_service` set. When `process!` is called:

1. **cm_service** — calls `process_#{cm_service}_event` (e.g. `process_postmark_event`), updates status to `processed` or `failed`
2. **host_service only** — gem does not enqueue the processing job. The event stays at `received` until the host app updates the status
3. **Neither set (log-only)** — same as host-service, stays at `received`

### Host-Service Events

Events with `host_service` set (but no `cm_service`) are logged by the gem but not processed. The host app owns the full lifecycle — it should update the status after its own processing:

```ruby
# after successful processing
event.update!(status: :processed, processed_at: Time.current)

# after failed processing
event.update!(status: :failed, error_message: e.message, processed_at: Time.current)
```

### Log-only Events

Events with neither `cm_service` nor `host_service` set are treated as log-only — they record the webhook receipt and payload without any processing. The status stays at `received`. This is useful for host apps that handle processing separately and just want the audit trail in the admin UI.

## Admin UI

When webhook logging is enabled, a **Webhook Events** section appears in the CM Admin sidebar with:

- **Index view** — filterable by search, status, service, event type, and created date
- **Show view** — detailed view with payload, error information, and processing timestamps
- **Status badges** — color-coded: blue (received), green (processed), red (failed)
