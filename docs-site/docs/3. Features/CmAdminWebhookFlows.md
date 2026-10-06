# Webhook Processing Flows

This document traces the complete flow for two real scenarios:

1. **DRE API** — Postmark email delivery tracking (gem-managed `cm_service`)
2. **Social Beat** — BrightData webhook logging (host-app-managed `host_service`)

---

## Scenario 1: DRE API — Postmark Email Webhook

### Context

DRE sends transactional emails via Postmark. Postmark sends webhook callbacks for delivery events (Delivery, Open, Bounce) to update the `CmEmailLog` recipient status.

- `enable_webhook_logging = true`
- Postmark credentials stored in Rails encrypted credentials (`Rails.application.credentials.dig(:postmark, :webhook_username)`, `webhook_password`)
- No custom webhook controllers — uses the gem's `PostmarkWebhooksController` directly
- No `host_service` enum defined

### Flow: Logging Enabled

```
Postmark HTTP POST
  |
  v
PostmarkWebhooksController#receive
  |  (inherits from WebhooksController#receive)
  |
  |-- enable_webhook_logging? --> true
  |
  v
log_webhook
  |
  v
find_existing_webhook_event  (PostmarkWebhooksController override)
  |
  |-- Returns nil  (Postmark cannot pre-create; event created on arrival)
  |
  v
create_webhook_event  (PostmarkWebhooksController override)
  |
  |-- webhook_event_id   = params[:MessageID]
  |-- webhook_event_type = params[:RecordType]
  |
  |-- create new CmWebhookEvent:
  |     cm_service:  :postmark
  |     event_type:  params[:RecordType]  (e.g. "Delivery", "Open", "Bounce")
  |     event_id:    params[:MessageID]
  |     eventable:   CmEmailLog.find_by(message_id: params[:MessageID])
  |     status:      :created
  |
  v
log_webhook (continued)
  |
  |-- attach_webhook_payload  (default base controller implementation)
  |     Attach raw_payload: webhook_payload.to_json --> ActiveStorage attachment
  |
  v
log_webhook (continued)
  |
  |-- @webhook_event.update!(status: :received)
  |     Status: created --> received
  |
  v
process_webhook_event  (base controller)
  |
  |-- @webhook_event present? --> yes
  |-- @webhook_event.log_only? --> no (cm_service is :postmark)
  |
  |-- ProcessWebhookEventJob.perform_later(@webhook_event.id)
  |
  v
Controller returns 200 OK  (async -- job runs in background)
  |
  v
ProcessWebhookEventJob#perform  (Sidekiq/background)
  |
  |-- CmWebhookEvent.find_by(id: webhook_event_id)
  |-- event.process!
  |
  v
CmWebhookEvent#process!
  |
  |-- log_only? --> no
  |-- perform_processing
        |
        |-- perform_cm_processing
        |     |-- cm_service present? --> yes (:postmark)
        |     |-- respond_to?("process_postmark_event")? --> yes
        |     |-- public_send("process_postmark_event")
        |           |
        |           v
        |     process_postmark_event
        |           |-- payload  (reads + parses raw_payload attachment)
        |           |-- ProcessPostmarkWebhookJob.perform_now(payload)
        |                 |
        |                 v
        |           ProcessPostmarkWebhookJob#perform
        |                 |-- message_id  = payload['MessageID']
        |                 |-- record_type = payload['RecordType']
        |                 |-- email_log   = CmEmailLog.find_by(message_id:)
        |                 |-- recipient   = payload['Recipient'] || payload['Email']
        |                 |
        |                 |-- case record_type
        |                       when 'Delivery'
        |                         --> update_recipient_delivery_status(delivered)
        |                       when 'Open'
        |                         --> update_recipient_delivery_status(opened)
        |                       when 'Bounce'
        |                         --> handle_bounce (hard_bounce / undeliverable / inactive_recipient)
        |
        |-- perform_host_processing  (empty -- DRE doesn't override)
        |
  |-- Success? --> update!(status: :processed, processed_at: now)
  |-- Error?   --> update!(status: :failed, error_message: e.message, processed_at: now)
```

### Flow: Logging Disabled

```
Postmark HTTP POST
  |
  v
PostmarkWebhooksController#receive
  |
  |-- enable_webhook_logging? --> false
  |
  v
process_webhook_inline  (PostmarkWebhooksController override)
  |
  |-- ProcessPostmarkWebhookJob.perform_now(webhook_payload)
  |     (webhook_payload = params.permit!.to_h -- a hash)
  |
  |-- Same job logic as above -- updates CmEmailLog recipient status
  |
  v
Controller returns 200 OK

No CmWebhookEvent record created. No ActiveStorage attachment.
Processing is synchronous (perform_now, not perform_later).
```

### Authentication (both flows)

```
before_action :authenticate_webhook
  |
  |-- username = Rails.application.credentials.dig(:postmark, :webhook_username)
  |-- password = Rails.application.credentials.dig(:postmark, :webhook_password)
  |
  |-- Both blank? --> head :not_found, abort
  |-- HTTP Basic Auth check via ActiveSupport::SecurityUtils.secure_compare
  |-- Mismatch? --> head :unauthorized, abort

before_action :validate_payload
  |
  |-- params[:RecordType].present? --> continue
  |-- Missing? --> head :bad_request, abort
```

---

## Scenario 2: Social Beat — BrightData Webhook Logging

### Context

Social Beat triggers BrightData scrapes for AI responses. Before calling BrightData, it pre-creates a `WebhookEvent` (social beat's own model, separate from `CmWebhookEvent`) and embeds the event ID in the callback URL. When BrightData finishes, it calls back with the results.

- `enable_webhook_logging = true`
- `host_service` enum defined: `{ bright_data: 0, gemini_batch: 1 }` (via `class_eval` in initializer)
- Custom controllers: `BrightDataWebhooksController`, `GeminiBatchWebhooksController`
- Social beat has TWO webhook models:
  - `WebhookEvent` — app's own model, pre-created before calling BrightData, holds the scrape response
  - `CmWebhookEvent` — gem's logging model, created when the webhook arrives, audit trail

### Pre-creation step (before webhook arrives)

```
Social Beat triggers BrightData scrape:
  |
  |-- host_app_event = WebhookEvent.create!(service: :chatgpt, eventable: ai_response, ...)
  |     This is social beat's OWN model, not CmWebhookEvent
  |
  |-- CmWebhookEvent.create!(
  |     host_service: :bright_data,
  |     event_type:   'Scraper',
  |     event_id:     host_app_event.id,
  |     eventable:    host_app_event,
  |     status:       :created
  |   )
  |     Pre-created audit log; the controller will fetch it and attach the incoming payload
  |
  |-- Callback URL: #{endpoint_url}/cm_admin/webhooks/bright_data/#{host_app_event.id}
  |     event.id is embedded in the URL
  |
  |-- BrightData is called with this callback URL
```

### Flow: Logging Enabled

```
BrightData HTTP POST  (to /cm_admin/webhooks/bright_data/#{event_id})
  |
  v
BrightDataWebhooksController#receive
  |  (inherits from WebhooksController#receive)
  |
  |-- enable_webhook_logging? --> true
  |
  v
log_webhook
  |
  v
find_existing_webhook_event  (BrightDataWebhooksController override)
  |
  |-- webhook_event_id   = params[:event_id]
  |-- webhook_event_type = webhook_payload['_json'].present? ? 'Scraper' : 'Notification'
  |-- webhook_eventable  = WebhookEvent.find_by(id: params[:event_id])
  |
  |-- CmWebhookEvent.find_by(host_service: :bright_data, event_id: ..., event_type: ...)
  |     |
  |     |-- Found? --> return pre-created audit event
  |     |-- Not found? --> nil  (host app should pre-create; no on-demand creation in controller)
  |
  v
log_webhook (continued)
  |
  |-- attach_webhook_payload  (default base controller implementation)
  |     Attach raw_payload: webhook_payload.to_json --> ActiveStorage attachment
  |
  v
log_webhook (continued)
  |
  |-- @webhook_event.update!(status: :received)
  |     Status: created --> received
  |
  v
process_webhook_event  (BrightDataWebhooksController override -- NOT base controller)
  |
  |-- @webhook_event present? --> yes
  |
  |-- sb_event = WebhookEvent.find(params[:event_id])
  |     (social beat's OWN WebhookEvent model, pre-created earlier)
  |
  |-- sb_event.process_event(webhook_payload)
  |     |
  |     v
  |   WebhookEvent#process_event
  |     |-- dispatches to process_#{eventable_type.underscore}_event(params)
  |     |-- e.g. process_ai_response_event(params):
  |           - Extract answer_html, answer_text, citations from params['_json'][0]
  |           - If markdown_response blank? --> trigger_bright_data_scrape, return
  |           - Create ActiveStorage blob for html_response
  |           - Schedule scraped_response_save job
  |           - Attach payload to WebhookEvent's own payload attachment
  |
  |-- @webhook_event.update!(status: :processed, processed_at: now)
  |
  v
Controller returns 200 OK

Note: Processing is SYNCHRONOUS in the controller.
The controller overrides process_webhook_event entirely -- it does NOT use
ProcessWebhookEventJob or the gem's perform_cm_processing/perform_host_processing.
The CmWebhookEvent is used purely as an audit log.
```

### Flow: Logging Disabled

```
BrightData HTTP POST
  |
  v
BrightDataWebhooksController#receive
  |
  |-- enable_webhook_logging? --> false
  |
  v
process_webhook_inline  (BrightDataWebhooksController override)
  |
  |-- sb_event = WebhookEvent.find(params[:event_id])
  |-- sb_event.process_event(webhook_payload)
  |     (same processing as above -- updates AI response with scrape results)
  |
  |-- WebhookEvent not found? --> silently does nothing
  |
  v
Controller returns 200 OK

No CmWebhookEvent record created. No ActiveStorage attachment.
WebhookEvent is still found and processed.
```

---

## Key Differences

| Aspect | DRE (Postmark) | Social Beat (BrightData) |
| --- | --- | --- |
| Service type | `cm_service: :postmark` (gem-managed) | `host_service: :bright_data` (host-app-managed) |
| Pre-creation | No — Postmark sends without pre-creation | Yes — `WebhookEvent` created before calling BrightData |
| Event creation | `create_webhook_event` creates on demand | `find_existing_webhook_event` returns pre-created event |
| Processing | Async via `ProcessWebhookEventJob` → `process!` → `process_postmark_event` | Synchronous in controller's `process_webhook_event` override |
| Two-level processing | Yes — uses `perform_cm_processing` | No — controller overrides `process_webhook_event` entirely |
| `process_webhook_inline` | `ProcessPostmarkWebhookJob.perform_now(webhook_payload)` | `WebhookEvent.find(...).process_event(webhook_payload)` |
| Eventable | `CmEmailLog` | `WebhookEvent` (social beat's own model) |
| Authentication | HTTP Basic Auth via Rails credentials | None (handled by route/URL obscurity) |
| Dual models | Single model (`CmWebhookEvent`) | Two models (`CmWebhookEvent` for logging + `WebhookEvent` for processing) |

---

## Status Lifecycle

```
created (0) --> received (1) --> processed (2)
                    |
                    +---------> failed (3)
```

- **created** — record exists but webhook hasn't arrived yet (pre-creation) or was just created by `find_existing_webhook_event`
- **received** — webhook arrived, `log_webhook` updated the status
- **processed** — processing completed successfully
- **failed** — processing raised an error, `error_message` captured
