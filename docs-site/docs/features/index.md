---
title: Features
sidebar_label: ✨ Features
description: "Optional Catalyst features: auditing, comments, email, webhooks, cron jobs, dashboards, AI and more."
doc_type: index
---

# Features

Optional features you can turn on in a Catalyst app. Most need a generator and a line in the initializer.

| Feature                                       | What it does                                                  |
| --------------------------------------------- | ------------------------------------------------------------- |
| [Auditing](./auditing.md)                     | Records which admin action made each PaperTrail version.      |
| [Record history](./record-history.md)         | Shows associated records' changes in the parent's history.    |
| [Trackable](./trackable.md)                   | Stores who created and last updated each record.              |
| [Comments & Mentions](./comments-mentions.md) | Comments tab with `@mentions` and email notifications.        |
| [Email](./email.md)                           | `Catalyst.send_email` with templates, attachments and logging. |
| [Webhooks](./webhooks.md)                     | Receives, logs and processes incoming webhooks.               |
| [Cron jobs](./cron-jobs.md)                   | Schedules and monitors shell commands on Sidekiq.             |
| [Workflows](./workflows.md)                   | Scheduled reports created by users or Catalyst AI.            |
| [Support tickets](./support-tickets.md)       | Support tickets synced with Bridge.                           |
| [Platform settings](./platform-settings.md)   | Runtime key-value settings edited by admins.                  |
| [Dashboards](./dashboards.md)                 | Metric cards, charts and tables with `dashboard`.          |
| [Catalyst AI](./catalyst-ai.md)               | In-app AI assistant.                                          |
| [MCP server](./mcp-server.md)                 | Exposes your models to AI clients over MCP.                   |
| [Error reporting](./error-reporting.md)       | Sends Catalyst's errors to Airbrake, Errbit or Sentry.        |
