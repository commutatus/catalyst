# Hatchbox Deployment Scripts

Version-control your Hatchbox build/deploy scripts. Hatchbox auto-detects these scripts during deployment.

## Setup

1. Copy `.hatchbox/` to your app root
2. Edit `lib/config.rb` with your `SLACK_WEBHOOK`
3. Commit and remove scripts from Hatchbox dashboard

## Auto-Detected from Hatchbox

| Variable | Source | Example |
|----------|--------|---------|
| App Name | `Rails.configuration.x.project_settings.name` | "Uddhava Staging" |
| Environment | `RAILS_ENV` | `staging` → "Staging" |
| Hatchbox URL | `HATCHBOX_APP_ID` + `LOG_ID` | Built automatically |

## Configuration

**`lib/config.rb`** - only `slack_webhook` is required (same for all apps):

```ruby
module Hatchbox
  module Config
    def self.slack_webhook
      'https://hooks.slack.com/services/...'
    end
  end
end
```

**APP_URL** - auto-detected from the `be_url` credential by `lib/notify.sh` for the "View Application" button:

```
APP_URL=https://myapp.example.com
```

If not set, the button simply won't appear in the Slack notification.

## Files

```
.hatchbox/
├── lib/
│   ├── config.rb                  # Edit SLACK_WEBHOOK here
│   ├── event_types.rb             # Slack payload definitions (don't touch)
│   ├── hatchbox_notification.rb   # Ruby notification entrypoint (don't touch)
│   └── notify.sh                  # Bash helper (don't touch)
├── pre-build                      # Deployment started
├── post-deploy                    # Deployment complete
└── failed-deploy                  # Deployment failed
```

## Slack Notification Format

The scripts send Slack notifications with the following format:

- **Title**: Deployment status header (Deployment Started, Deployment Complete, Deployment Failed)
- **Message**: App name with environment (e.g., "Uddhava Staging has started to deploy via Hatchbox. Environment: Staging")
- **Buttons**:
  - "View Hatchbox Log" - Links to the Hatchbox deployment log page
  - "View Application" - Links to the deployed app (only if APP_URL is set)
