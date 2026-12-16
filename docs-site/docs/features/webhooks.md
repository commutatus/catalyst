---
title: Webhooks
sidebar_label: 🪝 Webhooks
description: Receive, log and process incoming webhooks with Catalyst::WebhooksController and Catalyst::WebhookEvent.
sidebar_position: 6
---

# Webhooks

Catalyst provides a base webhooks controller and a `Catalyst::WebhookEvent` log. Incoming webhooks are authenticated, stored with their payload and processed in a background job, and the **Webhook Events** page shows each one's status.

## Quick example

```bash
rails g catalyst:add_webhook_events
rails db:migrate
```

```ruby title="config/initializers/catalyst.rb"
Catalyst.config.enable_webhook_processing = true
```

## Setup

### Enabling Webhook Logging

By default, webhook logging is disabled. To enable it, add the following to your initializer:

```ruby
Catalyst.config.enable_webhook_processing = true
```

When enabled, webhook events are stored as `Catalyst::WebhookEvent` records and processed asynchronously via `ProcessWebhookEventJob`. The **Webhook Events** admin panel shows all logged events with their service, event type, payload, status, and error information.

When disabled, webhooks are still processed — but synchronously via an overridden `process_webhook` (no `Catalyst::WebhookEvent` record is created). This separates **logging** from **processing**: the flag controls whether events are persisted, not whether they're handled.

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
rails g catalyst:add_webhook_events
rails db:migrate
```

> **Existing installs:** to link webhook events to recipients and capture clicked links (required for per-recipient open/click tracking and the Events tab), also run:
>
> ```bash
> rails g catalyst:add_webhook_event_recipient
> rails db:migrate
> ```
>
> The generated migration is idempotent — it skips columns that already exist (`recipient_type`/`recipient_id` + index, and `original_link`).

> **Note:** Webhook payloads are stored as ActiveStorage attachments (`raw_payload`). Ensure ActiveStorage is installed and configured in your host app (`rails active_storage:install`).

### Host App Services

The gem defines `ct_service` for gem-managed services (e.g. `postmark`). Host apps can define their own `host_service` enum for their own webhook sources:

```ruby
# config/initializers/catalyst.rb
Rails.application.reloader.to_prepare do
  Catalyst::WebhookEvent.class_eval do
    enum :host_service, { chatgpt: 0, gemini: 1, gemini_batch: 2 }
  end
end
```

Integer values are scoped per-column — `ct_service` and `host_service` are independent and may use overlapping integers (e.g. `ct_service: 0 = postmark`, `host_service: 0 = chatgpt`).

## How it works

### Base Controller

`Catalyst::WebhooksController` provides the shared flow for all webhook endpoints:

**When `enable_webhook_processing` is enabled (default flow):**

1. **Authenticates** the request via the `authenticate_webhook` before_action (override in subclass — unauthenticated requests never create `Catalyst::WebhookEvent` records)
2. **Finds** the existing webhook event via `find_existing_webhook_event` (override in subclass)
3. **Creates** one via `create_webhook_event` when no pre-created event exists (override in subclass — e.g. Postmark)
4. **Attaches** the incoming payload via `attach_webhook_payload` (skipped when `raw_payload` is already attached)
5. **Updates** the event status to `received` (only if it isn't already `received` or `processed`)
6. **Enqueues** `ProcessWebhookEventJob` for non-log-only events
7. Returns `200 OK` immediately

**When `enable_webhook_processing` is disabled:**

1. No `Catalyst::WebhookEvent` record is created
2. `process_webhook` is called — the default implementation is a no-op, so override it in the subclass to process `webhook_payload` synchronously (e.g. Postmark calls `PostmarkWebhookService.process(webhook_payload)`)
3. Returns `200 OK`

Host apps should pre-create webhook events before calling external services (e.g. embedding event.id in the callback URL); the controller then finds the existing event via `find_existing_webhook_event`. For gem-managed services like Postmark where no pre-creation is possible, the subclass implements `create_webhook_event` to create the record when the webhook arrives.

The job calls `event.process!` which:

- Returns early if the event is log-only (no service set)
- Calls `perform_ct_processing` (dispatches to `process_#{ct_service}_event`)
- Calls `perform_host_processing` (empty by default — override it by adding `app/models/concerns/catalyst/customisation/webhook_event.rb` in the host app)
- Updates status to `processed` on success (with `error_message` set from `processing_note` when provided) or `failed` with the raised error message on failure

#### Methods to Override

| Method                        | Required              | Description                                                                                                                                                                                                                                           |
| ----------------------------- | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `authenticate_webhook`        | Yes                   | Verifies the request before anything is logged or processed. Registered as a `before_action` on the base controller — override with your auth logic (HTTP Basic, HMAC signature, etc.) and render/abort to reject. Until you override it, every request gets a `401`.                 |
| `find_existing_webhook_event` | Yes                   | Returns the pre-created `Catalyst::WebhookEvent` or `nil`. Defaults to `nil`.                                                                                                                                                                                 |
| `create_webhook_event`        | When not pre-created  | Creates a `Catalyst::WebhookEvent` when `find_existing_webhook_event` returns `nil`. Used by gem-managed services that cannot pre-create (e.g. Postmark). Defaults to `nil`.                                                                                  |
| `attach_webhook_payload`      | Recommended           | Attaches the incoming webhook payload to `raw_payload`. Called after the event is found or created. Default implementation attaches `webhook_payload.to_json` unless `raw_payload` is already attached. Override if you need custom attachment logic. |
| `process_webhook`             | When logging disabled | Processes the webhook synchronously when `enable_webhook_processing` is `false`. The default implementation enqueues `ProcessWebhookEventJob` for logged events — call `super` to keep async processing.                                              |
| `webhook_event_type`          | Yes                   | Returns the event type string. Defaults to `params[:event_type]`.                                                                                                                                                                                     |
| `webhook_payload`             | Yes                   | Returns the webhook payload as a hash. Must be implemented by every subclass to explicitly permit safe fields. Stored as a JSON attachment via `raw_payload`.                                                                                         |
| `webhook_event_id`            | Optional              | Returns the external ID for deduplication. Defaults to `nil`.                                                                                                                                                                                         |
| `webhook_eventable`           | Optional              | Returns the associated record (polymorphic). Defaults to `nil`.                                                                                                                                                                                       |

### Example: Custom Webhook Controller

```ruby
module Catalyst
  class StripeWebhooksController < WebhooksController
    private

    # authenticate_webhook is already wired as a before_action by the base
    # controller — just override the method with your auth logic.
    def authenticate_webhook
      # Your authentication logic here
    end

    def find_existing_webhook_event
      ::Catalyst::WebhookEvent.find_by(host_service: :stripe, event_id: webhook_event_id)
    end

    def webhook_event_type
      params[:type]
    end

    def webhook_event_id
      request.headers['Stripe-Idempotency-Key']
    end
  end
end
```

### Pre-create Pattern (Host App)

Host apps pre-create webhook events before calling external services, embedding the event ID in the callback URL. When the webhook arrives, the controller finds the existing event and processes it:

```ruby
# Before calling the external service:
event = Catalyst::WebhookEvent.create!(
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
module Catalyst
  class BrightDataWebhooksController < WebhooksController
    private

    def find_existing_webhook_event
      ::Catalyst::WebhookEvent.find_by(event_id: params[:event_id])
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
# config/routes.rb (inside Catalyst::Engine.routes.draw)
scope :webhooks do
  post ':service/:event_id', to: Catalyst::WebhookRouter, as: :webhook_event
  post ':service', to: Catalyst::WebhookRouter, as: :webhook
end
```

`Catalyst::WebhookRouter` resolves `:service` to a controller by convention — `service=postmark` dispatches to `Catalyst::PostmarkWebhooksController#receive`, `service=bright_data` to `Catalyst::BrightDataWebhooksController#receive` — and responds with `404` when no matching `WebhooksController` subclass exists. The optional `:event_id` segment is exposed as `params[:event_id]`, which pre-create flows use to look up the event.

Any `Catalyst::XxxWebhooksController < Catalyst::WebhooksController` is therefore automatically reachable at `POST /cm_admin/webhooks/xxx` (and `POST /cm_admin/webhooks/xxx/:event_id`) — no host-app route needed. Add a custom route only when you need a non-conventional path:

```ruby
# config/routes.rb (host app)
post '/webhook/bright_data/:event_id', to: 'catalyst/bright_data_webhooks#receive'
```

### Built-in Postmark Integration

Catalyst includes a `PostmarkWebhooksController` that inherits from `WebhooksController`. It:

- Authenticates using HTTP Basic Auth with credentials from Rails encrypted credentials
- Validates the presence of `RecordType` parameter
- Creates the webhook event with `ct_service: :postmark` and `status: :created` (Postmark sends separate webhooks per recipient for the same `MessageID`, so events are not deduped by `MessageID` alone; identical redeliveries — same message, type, recipient and event timestamp — resolve to the original event via `find_existing_webhook_event`, so replayed webhooks don't double-count opens and clicks)
- Stores `MessageID` as the `event_id`
- Links to the associated `Catalyst::EmailLog` via polymorphic `eventable` (found by `MessageID`)
- Links the **recipient** the event belongs to: the log's `record` is used when it responds to `email` and matches the payload's `Recipient`/`Email` — events for CC/BCC recipients of the same message stay unlinked (`recipient: nil`) so they're never attributed to the To recipient
- Stores the clicked URL in `original_link` for Click events
- Permits the full payload for storage: message/delivery/bounce fields, `FirstOpen`, `OriginalLink`, `ClickLocation`, `UserAgent`, `Platform`, and the nested `Client`/`OS`/`Geo` objects
- When logging is disabled, processes inline via `PostmarkWebhookService.process(webhook_payload)`

The route is available at `POST /cm_admin/webhooks/postmark` (via the generic webhook router).

## Catalyst::WebhookEvent Model

The `Catalyst::WebhookEvent` model stores the following fields:

| Field           | Type                     | Description                                                                                                                                               |
| --------------- | ------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ct_service`    | integer (enum)           | Gem-managed service (e.g. `postmark: 0`)                                                                                                                  |
| `host_service`  | integer (enum)           | Host-app service — defined by host app                                                                                                                    |
| `event_type`    | string                   | Event type from the webhook payload (required)                                                                                                            |
| `raw_payload`   | ActiveStorage attachment | Full webhook payload stored as a file attachment                                                                                                          |
| `status`        | integer (enum)           | `created` (0), `received` (1), `processed` (2), or `failed` (3)                                                                                           |
| `event_id`      | string                   | External ID for deduplication                                                                                                                             |
| `uuid`          | string                   | Stable identifier assigned on creation (`SecureRandom`, backed by a unique index)                                                                         |
| `error_message` | text                     | Error message if processing failed                                                                                                                        |
| `processed_at`  | datetime                 | When the webhook was processed                                                                                                                            |
| `eventable`     | polymorphic              | Optional associated record (e.g. the `Catalyst::EmailLog` the webhook arrived for)                                                                                |
| `recipient`     | polymorphic              | Optional recipient the event belongs to (e.g. `EmailRecipient`) — populated at receipt by matching the payload's recipient email against the log's record |
| `original_link` | string                   | For Click events, the clicked URL (`OriginalLink`), denormalized at receipt so clicks can be grouped and counted in SQL                                   |

The `payload` method reads and parses the attachment on demand (cached per instance):

```ruby
event.payload # => { "MessageID" => "...", "RecordType" => "Delivery", ... }
```

There are no unique constraints on incoming webhook events (the only unique index is on `uuid`) — each incoming webhook is logged as a separate record. Processing idempotency (e.g. updating the same `Catalyst::EmailLog` recipient status for duplicate Postmark webhooks) must be handled by the service-specific processing logic (`PostmarkWebhookService` → `update_recipient_delivery_status`).

### Processing Dispatch

When `process!` is called (via `ProcessWebhookEventJob`):

1. Returns early if the event is log-only (neither `ct_service` nor `host_service` set)
2. **perform_ct_processing** — if `ct_service` is set, calls `process_#{ct_service}_event` (e.g. `process_postmark_event`)
3. **perform_host_processing** — empty by default; host apps override it by adding `app/models/concerns/catalyst/customisation/webhook_event.rb` to add app-specific processing
4. Updates status to `processed` on success or `failed` on error

### Log-only Events

Events with neither `ct_service` nor `host_service` set are treated as log-only — they record the webhook receipt and payload without any processing. The `process!` method returns early and the status stays at `received`. This is useful for host apps that handle processing separately and just want the audit trail in the admin UI.

## Admin UI

When webhook logging is enabled, a **Webhook Events** section appears in the Catalyst sidebar with:

- **Index view** — filterable by search (ID, UUID, event type, event ID, error), status, service, event type, and created date
- **Show view** — detailed view with UUID, payload, error information, and processing timestamps
- **Status badges** — color-coded: gray (created), blue (received), green (processed), red (failed)

## Related

- [Email](./email.md)
- [Generators](../reference/generators.md#add-webhook-events-generator)
