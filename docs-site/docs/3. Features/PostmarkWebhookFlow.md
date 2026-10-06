# Postmark Webhook Flow

This document explains the complete flow for Postmark email delivery webhooks in CM Admin, including sending the email, receiving the webhook, and processing the event.

---

## 1. Sending the Email

When an email is sent via `SendCmAdminEmailJob`, a `CmEmailLog` record is created and later updated with the Postmark `MessageID`.

**File:** `app/jobs/send_cm_admin_email_job.rb`

```ruby
email_job = create_email_log(...)
```

- Method: `create_email_log` — creates the `CmEmailLog` record.
- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/jobs/send_cm_admin_email_job.rb" lines="33-136" />

After the mail is delivered:

```ruby
postmark_message_id = delivered_mail.postmark_response&.dig('MessageID')
```

The `CmEmailLog` is updated with the `postmark_message_id`.

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/jobs/send_cm_admin_email_job.rb" lines="72-84" />

---

## 2. Postmark Sends the Webhook

Postmark sends an HTTP POST to the configured webhook URL when a delivery event occurs (Delivery, Open, Bounce, etc.).

The route is defined in the engine:

**File:** `config/routes.rb`

```ruby
scope :webhooks do
  post 'postmark', to: 'postmark_webhooks#receive', as: :postmark_webhook
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/config/routes.rb" lines="11-13" />

---

## 3. Receiving the Webhook

The request hits `CmAdmin::PostmarkWebhooksController#receive`, inherited from the base `WebhooksController`.

**File:** `app/controllers/cm_admin/webhooks_controller.rb`

```ruby
def receive
  if CmAdmin.config.enable_webhook_logging
    log_webhook
    process_webhook_event
  else
    process_webhook_inline
  end
  head :ok
rescue StandardError => e
  Rails.logger.error("Webhook processing failed: #{e.class} #{e.message}")
  Airbrake.notify(e, context: { message: 'Webhook processing failed' }) if defined?(Airbrake)
  head :internal_server_error
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/webhooks_controller.rb" lines="5-17" />

### 3.1 Authentication

Before `receive` runs, `authenticate_webhook` checks HTTP Basic Auth against Rails credentials.

**File:** `app/controllers/cm_admin/postmark_webhooks_controller.rb`

```ruby
def authenticate_webhook
  username = Rails.application.credentials.dig(:postmark, :webhook_username)
  password = Rails.application.credentials.dig(:postmark, :webhook_password)
  if username.blank? || password.blank?
    head :not_found
    throw :abort
  end

  authenticated = authenticate_or_request_with_http_basic do |u, p|
    ActiveSupport::SecurityUtils.secure_compare(u.to_s, username.to_s) &&
      ActiveSupport::SecurityUtils.secure_compare(p.to_s, password.to_s)
  end
  return if authenticated

  head :unauthorized
  throw :abort
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/postmark_webhooks_controller.rb" lines="46-62" />

### 3.2 Payload Validation

`validate_payload` ensures `RecordType` is present.

```ruby
def validate_payload
  return if params[:RecordType].present?

  head :bad_request
  throw :abort
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/postmark_webhooks_controller.rb" lines="64-69" />

---

## 4. Logging the Webhook

If `enable_webhook_logging` is true, `log_webhook` runs.

**File:** `app/controllers/cm_admin/webhooks_controller.rb`

```ruby
def log_webhook
  @webhook_event = find_existing_webhook_event || create_webhook_event
  return unless @webhook_event

  attach_webhook_payload unless @webhook_event.raw_payload.attached?
  return if @webhook_event.received?

  @webhook_event.update!(status: :received)
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/webhooks_controller.rb" lines="21-29" />

### 4.1 Find Existing Event

For Postmark, `find_existing_webhook_event` returns `nil` because Postmark sends multiple webhooks per `MessageID` (Delivery, Open, Bounce). Pre-creation is not practical.

```ruby
def find_existing_webhook_event
  nil
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/postmark_webhooks_controller.rb" lines="32-34" />

### 4.2 Create Webhook Event

Since no pre-created event exists, `create_webhook_event` creates a new `CmWebhookEvent`.

```ruby
def create_webhook_event
  ::CmWebhookEvent.create!(
    cm_service: :postmark,
    event_type: webhook_event_type,
    event_id: webhook_event_id,
    eventable: webhook_eventable,
    status: :created
  )
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/postmark_webhooks_controller.rb" lines="36-44" />

Values come from:

- `webhook_event_type` → `params[:RecordType]` (e.g. `"Delivery"`, `"Open"`, `"Bounce"`)
- `webhook_event_id` → `params[:MessageID]`
- `webhook_eventable` → `CmEmailLog.find_by(message_id: params[:MessageID])`

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/postmark_webhooks_controller.rb" lines="8-18" />

### 4.3 Attach Payload

The base controller attaches the raw webhook payload as an ActiveStorage attachment.

```ruby
def attach_webhook_payload
  return if @webhook_event.raw_payload.attached?

  @webhook_event.raw_payload.attach(
    io: StringIO.new(webhook_payload.to_json),
    filename: 'payload.json',
    content_type: 'application/json'
  )
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/webhooks_controller.rb" lines="58-69" />

The base controller raises `NotImplementedError` by default, so every subclass must explicitly define which params are safe to store:

```ruby
def webhook_payload
  raise NotImplementedError,
        "#{self.class.name} must implement #webhook_payload to explicitly permit safe fields"
end
```

For Postmark, `webhook_payload` explicitly permits known Postmark fields:

```ruby
def webhook_payload
  params.permit(:MessageID, :RecordType, :Recipient, :Email, :DeliveredAt, :ReceivedAt, :OpenedAt,
                :BouncedAt, :Type, :ServerID, :MessageStream, :Tag, :Details, :FirstOpen, :Metadata).to_h
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/postmark_webhooks_controller.rb" lines="20-23" />

### 4.4 Mark as Received

After attaching the payload, the event status is updated from `created` to `received`.

```ruby
@webhook_event.update!(status: :received)
```

---

## 5. Enqueue Processing

After logging, `process_webhook_event` enqueues a background job.

**File:** `app/controllers/cm_admin/webhooks_controller.rb`

```ruby
def process_webhook_event
  return unless @webhook_event
  return if @webhook_event.log_only?

  ProcessWebhookEventJob.perform_later(@webhook_event.id)
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/controllers/cm_admin/webhooks_controller.rb" lines="31-37" />

The controller immediately returns `200 OK`.

---

## 6. Background Processing

`ProcessWebhookEventJob` loads the event and calls `process!`.

**File:** `app/models/concerns/cm_admin/cm_webhook_event_handler.rb`

```ruby
def process!
  return if log_only?

  perform_processing
  update!(status: :processed, processed_at: Time.current, error_message: processing_note)
rescue StandardError => e
  update!(status: :failed, error_message: e.message, processed_at: Time.current)
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/concerns/cm_admin/cm_webhook_event_handler.rb" lines="5-12" />

### 6.1 Perform Processing

```ruby
def perform_processing
  perform_cm_processing
  perform_host_processing
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/concerns/cm_admin/cm_webhook_event_handler.rb" lines="14-17" />

### 6.2 CM Service Processing

`perform_cm_processing` dispatches to the service-specific handler.

```ruby
def perform_cm_processing
  return unless cm_service.present?
  return unless respond_to?("process_#{cm_service}_event")

  public_send("process_#{cm_service}_event")
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/concerns/cm_admin/cm_webhook_event_handler.rb" lines="19-25" />

For `cm_service: :postmark`, this calls `process_postmark_event`:

```ruby
def process_postmark_event
  ProcessPostmarkWebhookJob.perform_now(payload)
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/concerns/cm_admin/cm_webhook_event_handler.rb" lines="30-32" />

### 6.3 Host Service Processing

`perform_host_processing` is empty by default. Host apps can override it via `class_eval` to add custom processing.

```ruby
def perform_host_processing; end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/concerns/cm_admin/cm_webhook_event_handler.rb" lines="27-28" />

---

## 7. Postmark-Specific Processing

`ProcessPostmarkWebhookJob` performs the actual Postmark processing.

It reads the parsed payload from `CmWebhookEvent#payload`:

**File:** `app/models/cm_webhook_event.rb`

```ruby
def payload
  return {} unless raw_payload.attached?

  @payload ||= JSON.parse(raw_payload.download).with_indifferent_access
rescue JSON::ParserError
  {}
end
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/cm_webhook_event.rb" lines="29-35" />

Then it updates the `CmEmailLog` recipient status based on `RecordType` (Delivery, Open, Bounce, etc.).

---

## 8. Final Status Update

After `process_postmark_event` returns:

- On success: `process!` updates the event to `status: :processed` and sets `processed_at`.
- On error: it updates to `status: :failed` and stores the error message.

```ruby
update!(status: :processed, processed_at: Time.current, error_message: processing_note)
```

or

```ruby
update!(status: :failed, error_message: e.message, processed_at: Time.current)
```

- File reference: <ref_snippet file="/Users/kishoreg/Commutatus/cm-admin/app/models/concerns/cm_admin/cm_webhook_event_handler.rb" lines="9-11" />

---

## Summary Flow

```
Postmark HTTP POST
  |
  v
PostmarkWebhooksController#receive  (inherits from WebhooksController#receive)
  |
  |-- authenticate_webhook  (HTTP Basic Auth)
  |-- validate_payload      (RecordType present?)
  |
  |-- enable_webhook_logging? --> true
  |
  v
log_webhook
  |
  |-- find_existing_webhook_event  --> nil  (Postmark cannot pre-create)
  |-- create_webhook_event         --> creates CmWebhookEvent with status :created
  |-- attach_webhook_payload       --> attaches params as raw_payload
  |-- update status to :received
  |
  v
process_webhook_event
  |
  |-- ProcessWebhookEventJob.perform_later(event.id)
  |
  v
ProcessWebhookEventJob#perform
  |
  |-- event.process!
       |-- perform_processing
            |-- perform_cm_processing
                 |-- process_postmark_event
                      |-- ProcessPostmarkWebhookJob.perform_now(payload)
                           |-- updates CmEmailLog recipient status
            |-- perform_host_processing  (empty by default)
       |-- update status to :processed or :failed
```

---

## Key Files

| File | Purpose |
|------|---------|
| `app/jobs/send_cm_admin_email_job.rb` | Sends email and creates/updates `CmEmailLog` |
| `config/routes.rb` | Routes Postmark webhooks to `postmark_webhooks#receive` |
| `app/controllers/cm_admin/webhooks_controller.rb` | Base webhook receive, logging, and enqueue flow |
| `app/controllers/cm_admin/postmark_webhooks_controller.rb` | Postmark-specific overrides |
| `app/models/cm_webhook_event.rb` | Model with payload/display helpers |
| `app/models/concerns/cm_admin/cm_webhook_event_handler.rb` | Processing lifecycle concern |
| `app/jobs/process_postmark_webhook_job.rb` | Updates `CmEmailLog` recipient status |
