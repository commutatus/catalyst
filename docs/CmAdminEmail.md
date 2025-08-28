# Sending Email from CM Admin 📧

## Overview

The CM Admin email feature allows to send emails directly from the CM Admin. This documentation outlines how to use the CM Admin emails, including its configuration and examples.

## Usage

To user CM Admin email use the `CmAdmin.send_email` method.

### Attributes

- `from` (optional)

  - Specify from whom mail should be delivered. Takes only string.
  - If not specified, it will use the default from email from the project settings.

- `to`

  - Specify to whom mail should be delivered. Takes array or single emails.

- `cc` (optional)

  - Specify carbon copy recipients. Takes array or single emails.

- `bcc` (optional)

  - Specify blind carbon copy recipients. Takes array or single emails.

- `reply_to` (optional)

  - Specify reply-to email address. Takes only string.

- `subject`

  - subject of email. Takes only string

- `template` (optional)

  - template of email. Takes only symbol
  - options: `:blank`, `:standard`(default)

- `partial_file_path` (optional)

  - partial file path of email. Takes only string

- `partial_locals` (optional)

  - partial locals of email. Takes only hash

- `body`

  - body of email. takes html string or normal string.

- `button_text` (optional) and `button_link` (optional)
  - If email template requires a link with button, use these attributes.

- `attachments` (optional)
  - If email template requires attachments, use this attribute.

### Examples

Here are some examples of how to use the `CmAdmin.send_email` method to send emails:

```ruby
CmAdmin.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  partial_file_path: '/cm_admin/mailers/prospect_admin_notification',
  partial_locals: { user: User.last }
)
```

- With CC and BCC recipients:

```ruby
CmAdmin.send_email(
  to: 'user@example.com',
  cc: 'manager@example.com',
  bcc: ['admin@example.com', 'audit@example.com'],
  reply_to: 'noreply@example.com',
  subject: "Project Update",
  body: '<p>Here is the latest project update.</p>'
)
```

- With from email:

```ruby
CmAdmin.send_email(
  from: 'info@commutatus.com',
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  partial_file_path: '/cm_admin/mailers/prospect_admin_notification',
  partial_locals: { user: User.last }
)
```

- With Link Button:

```ruby
CmAdmin.send_email(
  to: ['info@commutatus.com'],
  subject: "New User Created!",
  partial_file_path: '/cm_admin/mailers/user_admin_notification',
  partial_locals: { user: User.last },
  button_text: 'View user',
  button_link: 'http://domain.com/user/1'
)
```

- For sending simple HTML content.

```ruby
CmAdmin.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  body: '<p>Simple HTML content to be added here.<p>'
)
```

Note: button_text and button_link are optional

- Sending Email with blank template

```ruby
CmAdmin.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  template: :blank,
  body: '<p>Simple HTML content to be added here.<p>'
)
```

- Sending Attachments with email

```ruby
CmAdmin.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  body: '<p>Simple HTML content to be added here.<p>'
  attachments: [
    {
      filename: 'sample.pdf', file_content: '...'
    },
    {
      filename: 'sample.pdf', url_path: '...'
    }
  ]
)
```

NOTE: attachments should be a array of hash, hash should have two keys only:

1. filename
2. file_content or url_path

NOTE: file_content should be base64 encoded string of file content/blob. We can use

1. `Base64.encode64(File.open(file_path).read)` to read the file content from a file path and encode it.
2. `Base64.encode64(URI.open(file_url).read)` to read the file content from a url and encode it.
