# In-app Notifications

`CmAdmin.notify` shows a notification to admin users while they have the admin panel open. Use it to tell
someone that a background job finished, without them reloading the page.

## Setup

```bash
rails g cm_admin:add_notifications
rails db:migrate
```

This creates the `cm_notifications` and `cm_notification_receipts` tables. Notifications are delivered over
Action Cable, so the host app needs a working cable adapter (`config/cable.yml`).

## Usage

```ruby
CmAdmin.notify(
  user,
  title: "Users export is ready",
  body: "1,204 rows exported.",
  type: :success,
  link: "/cm_admin/ct_file_exports/12",
  link_text: "View export"
)
```

| Option      | Description                                                         |
| ----------- | ------------------------------------------------------------------- |
| `title`     | Required. Plain text.                                               |
| `body`      | Optional second line. Plain text.                                   |
| `type`      | `:info` (default), `:success`, `:warning` or `:danger`.             |
| `link`      | Optional path or `http(s)` URL shown as a link in the notification. |
| `link_text` | Text of the link. Defaults to "View".                               |

The first argument is the audience: a user, a `CmRole`, or `:everyone`.

Title and body are escaped, so they can safely include user-entered values.

## Built-in notifications

Once the migration has run, file exports and file imports notify the user who started them when the job
finishes, in addition to the existing email.
