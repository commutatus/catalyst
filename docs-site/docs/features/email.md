---
title: Email
sidebar_label: 📧 Email
description: Send emails with Catalyst.send_email, with templates, attachments and delivery logging.
sidebar_position: 5
---

# Email

`Catalyst.send_email` sends an email using a partial or HTML body, with optional CC/BCC, a link button and attachments. Deliveries can be logged to `ct_email_logs`.

## Quick example

```ruby
Catalyst.send_email(
  to: ["anbu@commutatus.com"],
  subject: "[DMSv2] New Prospect Created!",
  partial_file_path: "/catalyst/mailers/prospect_admin_notification",
  partial_locals: { user: User.last }
)
```

## Configuration

Email logging is disabled by default. To enable it:

```ruby title="config/initializers/catalyst.rb"
Catalyst.config.enable_email_logging = true
```

```bash
rails g catalyst:add_email_logs
rails db:migrate
```

Every email sent through `Catalyst.send_email` is then logged in `ct_email_logs` with delivery status, failure reasons and recipient tracking.

Emails go out through your app's Action Mailer delivery method. The `postmark-rails` gem is optional: with Postmark, the log also stores its message ID and explains its errors.

## Options

| Option              | Required | Default         | Description                                                                                                                      |
| ------------------- | -------- | --------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `from`              | No       | project setting | Sender address.                                                                                                                  |
| `to`                | Yes      | —               | Recipients. Array or single address.                                                                                             |
| `cc`                | No       | —               | CC recipients. Array or single address.                                                                                          |
| `bcc`               | No       | —               | BCC recipients. Array or single address.                                                                                         |
| `reply_to`          | No       | —               | Reply-to address.                                                                                                                |
| `subject`           | Yes      | —               | Email subject.                                                                                                                   |
| `template`          | No       | `:standard`     | Layout: `:standard` or `:blank`.                                                                                                 |
| `partial_file_path` | No       | —               | Path to the partial used as the email body.                                                                                      |
| `partial_locals`    | No       | —               | Locals passed to the partial.                                                                                                    |
| `body`              | No       | —               | HTML or plain-text body.                                                                                                         |
| `button_text`       | No       | —               | Label for the link button (with `button_link`).                                                                                  |
| `button_link`       | No       | —               | URL for the link button.                                                                                                         |
| `attachments`       | No       | —               | Array of attachment hashes. See [Notes](#notes).                                                                                 |
| `record`            | No       | —               | Record to link the email log to. Sets `module_name`, `record_type`, `record_id` and `record_url`.                                |
| `notify_on_failure` | No       | `true`          | Send an admin notification email when delivery fails. Set to `false` for failure-notification emails themselves, to avoid loops. |
| `email_purpose`     | No       | `:transactional` | Purpose of the email: `:transactional` or `:marketing`. Stored on the email log and sent to Postmark as the message tag. `:marketing` emails add an unsubscribe link. See [Unsubscribe links](#unsubscribe-links). |

## Recipes

### Email with a partial template

```ruby
Catalyst.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  partial_file_path: '/catalyst/mailers/prospect_admin_notification',
  partial_locals: { user: User.last }
)
```

### CC, BCC and reply-to

```ruby
Catalyst.send_email(
  to: 'user@example.com',
  cc: 'manager@example.com',
  bcc: ['admin@example.com', 'audit@example.com'],
  reply_to: 'noreply@example.com',
  subject: "Project Update",
  body: '<p>Here is the latest project update.</p>'
)
```

### Custom from address

```ruby
Catalyst.send_email(
  from: 'info@commutatus.com',
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  partial_file_path: '/catalyst/mailers/prospect_admin_notification',
  partial_locals: { user: User.last }
)
```

### Link button

```ruby
Catalyst.send_email(
  to: ['info@commutatus.com'],
  subject: "New User Created!",
  partial_file_path: '/catalyst/mailers/user_admin_notification',
  partial_locals: { user: User.last },
  button_text: 'View user',
  button_link: 'http://domain.com/user/1'
)
```

### Plain HTML body

```ruby
Catalyst.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  body: '<p>Simple HTML content to be added here.</p>'
)
```

### Blank template

```ruby
Catalyst.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  template: :blank,
  body: '<p>Simple HTML content to be added here.</p>'
)
```

### Attachments

```ruby
Catalyst.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  body: '<p>Simple HTML content to be added here.</p>',
  attachments: [
    { filename: 'sample.pdf', file_content: '...' },
    { filename: 'sample.pdf', url_path: '...' }
  ]
)
```

### Unsubscribe links

Emails sent with `email_purpose: :marketing` get an **Unsubscribe** link next to the footer text. It opens a page in the Catalyst sign-in card style where the recipient confirms. After that, Catalyst skips the address for every marketing email: the email log for a skipped send has the status **Skipped** and the recipient status **unsubscribed**. Transactional emails are not affected.

```ruby
Catalyst.send_email(
  to: User.where(marketing_opt_in: true).pluck(:email),
  subject: "What's new this month",
  partial_file_path: "/mailers/monthly_update",
  email_purpose: :marketing
)
```

Set-up:

```bash
rails g catalyst:add_email_unsubscriptions
rails db:migrate
```

The generator adds the `email_purpose` column to `ct_email_logs`. It is required: `Catalyst::EmailLog` declares `email_purpose` as an enum (`transactional`, `marketing`, default `transactional`) and every logged email writes it, so email delivery fails until the migration has run.

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  # Where the unsubscribe page is served. Defaults to credentials[:be_url].
  config.email_unsubscribe_base_url = "https://admin.example.com"
  # Optional: list unsubscriptions in the admin, with a Resubscribe action
  config.included_models += [Catalyst::EmailUnsubscription]
end
```

How it works:

- The link carries a signed token for one recipient and purpose. It does not expire, so links in old emails keep working, and no sign-in is needed.
- Because the link is for one recipient, a marketing email is **sent as a separate message to each address** in `to`, `cc` and `bcc`, each with its own email log.
- Unsubscribes are stored per address and purpose in `ct_email_unsubscriptions`, so unsubscribing from `marketing` does not stop `transactional` emails.
- Recipients cannot resubscribe themselves. An admin can, from the unsubscription's page in the admin.
- To change the footer wording, override `app/views/catalyst/mailer/_unsubscribe_footer.html.slim` in the host app. It receives `unsubscribe_url` and `label`.

## Notes

- Each attachment is a hash with `filename` plus `file_content` (base64) **or** `url_path`.
- `file_content` is the base64-encoded file:
  - From a path: `Base64.encode64(File.open(file_path).read)`
  - From a URL: `Base64.encode64(URI.open(file_url).read)`

## Related

- [Webhooks](./webhooks.md): open and click tracking
- [Generators](../reference/generators.md#add-email-logs-generator)
- [Configuration](../customization/configuration.md)
