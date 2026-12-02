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

## Notes

- Each attachment is a hash with `filename` plus `file_content` (base64) **or** `url_path`.
- `file_content` is the base64-encoded file:
  - From a path: `Base64.encode64(File.open(file_path).read)`
  - From a URL: `Base64.encode64(URI.open(file_url).read)`

## Related

- [Webhooks](./webhooks.md): open and click tracking
- [Generators](../reference/generators.md#add-email-logs-generator)
- [Configuration](../customization/configuration.md)
