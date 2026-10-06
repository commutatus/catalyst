# Webhook Logging in CM Admin

## Overview

CM Admin provides a base `WebhooksController` that handles incoming webhook requests with async processing and a debug UI. Vendor-specific webhook controllers inherit from this base class and override the methods they need.

## Configuration

### Enabling Webhook Logging

By default, webhook logging is disabled. To enable it, add the following to your initializer:

```ruby
CmAdmin.config.enable_webhook_logging = true
```

When enabled, webhook events are stored as `CmWebhookEvent` records and processed asynchronously via `ProcessWebhookEventJob`. The **Webhook Events** admin panel shows all logged events with their service, event type, payload, status, and error information.

When disabled, webhooks are still processed — but synchronously via `process_webhook_inline` (no `CmWebhookEvent` record is created). This separates **logging** from **processing**: the flag controls whether events are persisted, not whether they're handled.

### Postmark Webhook Credentials

The built-in Postmark webhook integration uses HTTP Basic Auth. Credentials are stored in Rails encrypted credentials. Add the following to your credentials file (`rails credentials:edit`):

```yaml
postmark:
  webhook_username: your_username
  webhook_password: your_password
```

The controller reads these via `Rails.application.credentials.dig(:postmark, :webhook_username)` and `Rails.application.credentials.dig(:postmark, :webhook_password)`.

### Setting Up the Database Table

Run the generator to create the migration:

```bash
rails g cm_admin:add_webhook_events
rails db:migrate
```

> **Note:** Webhook payloads are stored as ActiveStorage attachments (`raw_payload`). Ensure ActiveStorage is installed and configured in your host app (`rails active_storage:install`).

### Host App Services

The gem defines `cm_service` for gem-managed services (e.g. `postmark`). Host apps can define their own `host_service` enum for their own webhook sources:

```ruby
# config/initializers/cm_admin.rb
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

**When `enable_webhook_logging` is enabled (default flow):**

1. **Finds** the existing webhook event via `find_existing_webhook_event` (override in subclass)
2. **Creates** one via `create_webhook_event` when no pre-created event exists (override in subclass — e.g. Postmark)
3. **Attaches** the incoming payload via `attach_webhook_payload`
4. **Updates** the event status to `received`
5. **Enqueues** `ProcessWebhookEventJob` for any non-log-only event
6. Returns `200 OK` immediately

**When `enable_webhook_logging` is disabled:**

1. Calls `process_webhook_inline` (override in subclass — synchronous, no record created)
2. Returns `200 OK`

Host apps should pre-create webhook events before calling external services (e.g. embedding event.id in the callback URL); the controller then finds the existing event via `find_existing_webhook_event`. For gem-managed services like Postmark where no pre-creation is possible, the subclass implements `create_webhook_event` to create the record when the webhook arrives.

The job calls `event.process!` which:
- Returns early if the event is log-only (no service set)
- Calls `perform_cm_processing` (dispatches to `process_#{cm_service}_event`)
- Calls `perform_host_processing` (empty by default — override in host app via class_eval)
- Updates status to `processed` on success or `failed` on error

#### Methods to Override

| Method | Required | Description |
| --- | --- | --- |
| `find_existing_webhook_event` | Yes | Returns the pre-created `CmWebhookEvent` or `nil`. Defaults to `nil`. |
| `create_webhook_event` | When not pre-created | Creates a `CmWebhookEvent` when `find_existing_webhook_event` returns `nil`. Used by gem-managed services that cannot pre-create (e.g. Postmark). Defaults to `nil`. |
| `attach_webhook_payload` | Recommended | Attaches the incoming webhook payload to `raw_payload`. Called after the event is found or created. Default implementation attaches `webhook_payload.to_json`. Override if you need custom attachment logic. |
| `process_webhook_inline` | When logging disabled | Processes the webhook synchronously without creating a record. Override when `enable_webhook_logging` is `false`. Defaults to no-op. |
| `webhook_event_type` | Yes | Returns the event type string. Defaults to `params[:event_type]`. |
| `webhook_payload` | Yes | Returns the webhook payload as a hash. Must be implemented by every subclass to explicitly permit safe fields. Stored as a JSON attachment via `raw_payload`. |
| `webhook_event_id` | Optional | Returns the external ID for deduplication. Defaults to `nil`. |
| `webhook_eventable` | Optional | Returns the associated record (polymorphic). Defaults to `nil`. |

### Example: Custom Webhook Controller

```ruby
module CmAdmin
  class StripeWebhooksController < WebhooksController
    before_action :authenticate_webhook

    private

    def find_existing_webhook_event
      ::CmWebhookEvent.find_by(host_service: :stripe, event_id: webhook_event_id)
    end

    def webhook_event_type
      params[:type]
    end

    def webhook_event_id
      request.headers['Stripe-Idempotency-Key']
    end

    def authenticate_webhook
      # Your authentication logic here
    end
  end
end
```

### Pre-create Pattern (Host App)

Host apps pre-create webhook events before calling external services, embedding the event ID in the callback URL. When the webhook arrives, the controller finds the existing event and processes it:

```ruby
# Before calling the external service:
event = CmWebhookEvent.create!(
  host_service: :chatgpt,
  event_type: 'BrightData',
  event_id: 'evt_123',
  status: :created
)
event.raw_payload.attach(
  io: StringIO.new('{}'),
  filename: 'payload.json',
  content_type: 'application/json'
)

# In the webhook controller:
module CmAdmin
  class BrightDataWebhooksController < WebhooksController
    private

    def find_existing_webhook_event
      ::CmWebhookEvent.find_by(event_id: params[:event_id])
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
  post 'postmark', to: 'postmark_webhooks#receive', as: :postmark_webhook
end
```

Host apps can add their own routes in the host app's routes file:

```ruby
# config/routes.rb (host app)
post '/webhook/bright_data/:event_id', to: 'cm_admin/bright_data_webhooks#receive'
```

### Built-in Postmark Integration

CM Admin includes a `PostmarkWebhooksController` that inherits from `WebhooksController`. It:

- Authenticates using HTTP Basic Auth with credentials from Rails encrypted credentials
- Validates the presence of `RecordType` parameter
- Finds or creates the webhook event with `cm_service: :postmark` (Postmark sends webhooks without pre-creation)
- Extracts `MessageID` as the event ID for deduplication
- Links to the associated `CmEmailLog` via polymorphic `eventable`
- When logging is disabled, processes inline via `ProcessPostmarkWebhookJob.perform_now` with the parsed payload

The route is available at `POST /cm_admin/webhooks/postmark`.

## CmWebhookEvent Model

The `CmWebhookEvent` model stores the following fields:

| Field | Type | Description |
| --- | --- | --- |
| `cm_service` | integer (enum) | Gem-managed service (e.g. `postmark: 0`) |
| `host_service` | integer (enum) | Host-app service — defined by host app |
| `event_type` | string | Event type from the webhook payload (required) |
| `raw_payload` | ActiveStorage attachment | Full webhook payload stored as a file attachment |
| `status` | integer (enum) | `created` (0), `received` (1), `processed` (2), or `failed` (3) |
| `event_id` | string | External ID for deduplication |
| `error_message` | text | Error message if processing failed |
| `processed_at` | datetime | When the webhook was processed |
| `eventable` | polymorphic | Optional associated record |

The `payload` method reads and parses the attachment on demand (cached per instance):

```ruby
event.payload # => { "MessageID" => "...", "RecordType" => "Delivery", ... }
```

There are no unique constraints on webhook events — each incoming webhook is logged as a separate record. Processing idempotency (e.g. updating the same `CmEmailLog` recipient status for duplicate Postmark webhooks) must be handled by the service-specific processing job.

### Processing Dispatch

When `process!` is called (via `ProcessWebhookEventJob`):

1. Returns early if the event is log-only (neither `cm_service` nor `host_service` set)
2. **perform_cm_processing** — if `cm_service` is set, calls `process_#{cm_service}_event` (e.g. `process_postmark_event`)
3. **perform_host_processing** — empty by default; host apps override via class_eval to add app-specific processing
4. Updates status to `processed` on success or `failed` on error

### Host-Service Processing

Host apps override `perform_host_processing` to add their own processing logic. Reopen the model via class_eval and override the method:

```ruby
# In the host app
Rails.application.reloader.to_prepare do
  CmWebhookEvent.class_eval do
    def perform_host_processing
      return unless host_service.present?
      return unless respond_to?("process_#{host_service_name}_event")

      public_send("process_#{host_service_name}_event")
    end

    def process_chatgpt_event
      # App-specific processing logic
    end
  end
end
```

### Log-only Events

Events with neither `cm_service` nor `host_service` set are treated as log-only — they record the webhook receipt and payload without any processing. The `process!` method returns early and the status stays at `received`. This is useful for host apps that handle processing separately and just want the audit trail in the admin UI.

## Admin UI

When webhook logging is enabled, a **Webhook Events** section appears in the CM Admin sidebar with:

- **Index view** — filterable by search, status, service, event type, and created date
- **Show view** — detailed view with payload, error information, and processing timestamps
- **Status badges** — color-coded: gray (created), blue (received), green (processed), red (failed)
