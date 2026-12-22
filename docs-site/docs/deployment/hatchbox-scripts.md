---
title: "Hatchbox Scripts"
sidebar_label: 📜 Hatchbox Scripts
description: "Version-controlled Hatchbox build and deploy scripts with Slack notifications and Sentry deploy markers."
sidebar_position: 4
---

# Hatchbox Scripts

Version-control your Hatchbox build/deploy scripts. Hatchbox auto-detects these scripts during deployment.

The scripts are optional: Catalyst never copies them or warns about them unless your app opts in.

## Setup

1. Run `rails g catalyst:hatchbox` in your app. It copies `.hatchbox/` to the app root and writes the checksum marker `.deploy-config`.
2. Set the [environment variables](#environment-variables) in Hatchbox.
3. Commit the changes and remove scripts from the Hatchbox dashboard.

## Keeping Config in Sync

Hatchbox reads `.hatchbox/` from the **deployed app's git repo** — gems installed via Bundler are never scanned. So when you update the `Catalyst` gem and its bundled config changes, sync it into your app:

```bash
rake catalyst:deploy_config:sync
```

The gem stores all deploy config files in a `deploy-config/` directory at the gem root. The sync task copies everything inside `deploy-config/` to your app root and writes a `.deploy-config` marker file tracking a SHA256 checksum of the bundled config.

| Mechanism | When it runs | Behavior |
|-----------|--------------|----------|
| `rake catalyst:deploy_config:sync` | Manual, after each `Catalyst` gem update | Copies everything from the gem's `deploy-config/` directory into the app root and writes the checksum marker (`.deploy-config` at app root) |
| App boot check (development) | Every boot, only in apps with a `.deploy-config` marker | Warns like the pending-migrations alert when the marker checksum differs from the gem's `deploy-config/` checksum — sync is never done automatically |
| `rake catalyst:deploy_config:check` | CI | Fails the build when config is out of date (add after `bundle update Catalyst`) |

To add new deploy config files in the future, just drop them into `deploy-config/` in the gem source — no code changes needed. The checksum changes automatically and every app that installed the scripts gets the sync warning on next boot.

After syncing, **commit the changes before deploying** — Hatchbox picks them up from git, not from a boot-time copy.

## Environment Variables

| Variable                            | Used for                                                                             | Example                                 |
| ----------------------------------- | -------------------------------------------------------------------------------------| --------------------------------------- |
| `APP_NAME`                          | App name shown in the notification message                                           | `My App Staging`                        |
| `APP_URL`                           | "View Application" button                                                            | `https://myapp-staging.com`             |
| `SLACK_WEBHOOK_URL`                 | Slack webhook to post to                                                             | `https://hooks.slack.com/services/...`  |
| `HATCHBOX_APP_ID` + `LOG_ID`        | "View Hatchbox Log" button                                                           | Provided by Hatchbox                    |
| `DEPLOYMENT_ALERTS`                 | Set to `false` to skip notifications entirely                                        | `true`                                  |
| `SENTRY_AUTH_TOKEN`                 | Project upload token for deploy markers                                              | From your error tracker's project       |
| `SENTRY_URL`                        | Sentry-compatible API base URL (required for deploy markers)                         | `https://sentry.io`                     |
| `SENTRY_ORG`                        | Sentry organization slug (required for deploy markers)                               | `my-org`                                |
| `SENTRY_RELEASE`                    | Release version for the deploy marker                                                | A git commit SHA                        |

## Configuration

**`lib/config.rb`** - every value is read from the environment, so the scripts stay independent of the host app:

```ruby
module Hatchbox
  module Config
    def self.app_name
      ENV.fetch('APP_NAME', nil)
    end

    def self.slack_webhook
      ENV.fetch('SLACK_WEBHOOK_URL', nil)
    end
  end
end
```

Set `SLACK_WEBHOOK_URL` in your Hatchbox environment variables to the Slack channel/workspace you want to post to. If unset, deployment notifications are skipped and the script warns that the variable isn't set.

## Skipping Notifications

Set `DEPLOYMENT_ALERTS` to `false` in your Hatchbox environment variables to stop deployment notifications from being sent during Hatchbox builds:

```
DEPLOYMENT_ALERTS=false
```

When it's disabled, `hatchbox_notification.rb` exits before sending any Slack notification. This is useful for suppressing notifications in certain environments (e.g. CI builds, preview apps).

## Sentry Deploy Markers

When `SENTRY_AUTH_TOKEN` is present in the Hatchbox environment, `post-deploy` also runs `lib/record_deploy.rb`. The script uses the Sentry release API directly, so the host app does not need `sentry-cli` installed. It creates the release and then records a deploy for the current environment, equivalent to:

```bash
sentry-cli releases new "$SENTRY_RELEASE"
sentry-cli releases deploys "$SENTRY_RELEASE" new -e "$RAILS_ENV"
```

Set `SENTRY_AUTH_TOKEN`, `SENTRY_URL` and `SENTRY_ORG`; the script skips with a warning when any of them is missing. Use the upload token from your error tracker's project for the app being deployed; the token determines which project receives the release and deploy marker. The deploy environment is `RAILS_ENV`, falling back to `production`. `SENTRY_RELEASE` is optional and defaults to `HATCHBOX_REVISION`, then `GIT_SHA`, then the current git commit, then the `REVISION` file.

Deploy-marker failures never fail the Hatchbox deploy. The script prints a warning and exits successfully, so an error-tracker outage or token problem does not block a release. Unset `SENTRY_AUTH_TOKEN` to skip deploy markers for an environment.

## Files

```
.hatchbox/
├── lib/
│   ├── config.rb                  # Env-var values for the notifications (APP_NAME, APP_URL, etc.)
│   ├── event_types.rb             # Slack payload definitions (don't touch)
│   ├── hatchbox_notification.rb   # Notification entrypoint, run via ruby (don't touch)
│   └── record_deploy.rb           # Sentry release/deploy marker, run when SENTRY_AUTH_TOKEN is set
├── pre-build                      # Deployment started
├── post-deploy                    # Deployment complete
└── failed-deploy                  # Deployment failed
```

## Slack Notification Format

The scripts send compact Slack notifications with the following format:

- **Title**: Deployment status header (Deployment Started, Deployment Complete, Deployment Failed)
- **Message**: One line with the app name and status (e.g., ":hourglass_flowing_sand: My App - Staging has started to deploy via Hatchbox.")
- **Buttons**:
  - "View on Hatchbox" - Links to the Hatchbox deployment log page
  - "View Application" - Links to the deployed app (`APP_URL`)

## Related

- [Catalyst config](./catalyst-config.md)
- [Deploy on Hatchbox](./deploy-on-hatchbox.md)
