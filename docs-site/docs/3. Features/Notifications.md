# In-app Notifications

`CmAdmin.notify` shows a notification to admin users, as a toast or as a banner. By default they see it on
their next page load. Pass `realtime: true` to also show it straight away to anyone who has the admin panel
open, for example to tell someone that a background job finished without them reloading the page.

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
  link_text: "View export",
  realtime: true
)
```

| Option      | Description                                                         |
| ----------- | ------------------------------------------------------------------- |
| `title`     | Required. Plain text.                                               |
| `body`      | Optional second line. Plain text.                                   |
| `type`      | `:info` (default), `:success`, `:warning` or `:danger`.             |
| `link`      | Optional path or `http(s)` URL shown as a link in the notification. |
| `link_text` | Text of the link. Defaults to "View".                               |
| `display`   | `:toast` (default) or `:banner`, an alert at the top of the page.   |
| `realtime`  | `false` (default) or `true`, to also push it to open admin pages.   |

The first argument is the audience: a user, a `CmRole`, or `:everyone`.

Title and body are escaped, so they can safely include user-entered values.

Each user sees a notification once. One that nobody opens the admin panel for expires after 7 days, or at
`expires_at` if you pass one. Expired rows are only hidden — delete them periodically with
`CmNotification.prune_expired!` from a cron or recurring job.

## Flash toasts

Flash messages (`flash[:notice]`, `flash[:success]`, `flash[:alert]`), custom action toasts and the
`toastMessage` JavaScript helper use the same toast design and appear in the same stack as `CmAdmin.notify`
toasts. Custom action banners (`alert_type: :banner`) are unchanged.

## Built-in notifications

Once the migration has run, file exports and file imports notify the user who started them when the job
finishes, in addition to the existing email.
