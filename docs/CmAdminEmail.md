# Sending Email from CM Admin 📧

## Overview

The CM Admin email feature allows to send emails directly from the CM Admin. This documentation outlines how to use the CM Admin emails, including its configuration and examples.

## Usage

To user CM Admin email use the `CmAdmin.send_email` method.

### Attributes

- `to`

  - Specify to whom mail should be delivered. Takes array or single emails.

- `subject`

  - subject of email. Takes only string

- `body`

  - body of email. takes html string or normal string.

- `button_text` (optional) and `button_link` (optional)
  - If email template requires a link with button, use these attributes.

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


For sending simple HTML content.
```ruby
CmAdmin.send_email(
  to: ['anbu@commutatus.com'],
  subject: "[DMSv2] New Prospect Created!",
  body: '<p>Simple HTML content to be added here.<p>'
)
```
Note: button_text and button_link are optional