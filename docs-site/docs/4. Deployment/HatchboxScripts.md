# Hatchbox Deployment Scripts

Version-control your Hatchbox build/deploy scripts. Hatchbox auto-detects these scripts during deployment.

## Setup

1. Copy `.hatchbox/` to your app root
2. Edit `config` with your `SLACK_WEBHOOK`
3. Set `APP_URL` in Hatchbox environment variables (optional)
4. Commit and remove scripts from Hatchbox dashboard

## Auto-Detected from Hatchbox

| Variable | Source | Example |
|----------|--------|---------|
| App Name | `DIR` path | `uddhava-staging` → "Uddhava Staging" |
| Environment | `RAILS_ENV` | `staging` → "staging" |
| Hatchbox URL | `HATCHBOX_APP_ID` | Built automatically |

## Configuration

**config file** - only `SLACK_WEBHOOK` is required (same for all apps):

```bash
SLACK_WEBHOOK="https://hooks.slack.com/services/..."
```

**APP_URL** - set in Hatchbox environment variables for "View Application" button:

```
APP_URL=https://myapp.example.com
```

If not set, the button simply won't appear in the Slack notification.

## Files

```
.hatchbox/
├── config        # Edit SLACK_WEBHOOK here
├── lib/slack.sh # Slack helper (don't touch)
├── pre-build     # Deployment started
├── post-deploy  # Deployment complete
└── failed-deploy # Deployment failed
```

## Slack Notification Format

The scripts send Slack notifications with the following format:

- **Title**: Deployment status (Deployment Started, Deployment Complete, Deployment Failed)
- **Message**: App name with environment (e.g., "Uddhava Staging has started to deploy via Hatchbox. Environment: staging")
- **Buttons**:
  - "View on Hatchbox" / "View Logs" - Links to Hatchbox deployment page
  - "View Application" - Links to the deployed app (only if APP_URL is set)
