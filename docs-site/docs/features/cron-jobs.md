---
title: Cron Jobs
sidebar_label: ⏰ Cron Jobs
description: Create, schedule, run and monitor cron jobs from the admin panel with Sidekiq.
sidebar_position: 7
---

# Cron Jobs

`Catalyst::CronJob` lets admins create, enable, disable, run and inspect scheduled shell commands from Catalyst. Jobs run on Sidekiq through `sidekiq-cron`, and every run is logged in `Catalyst::CronJobLog`.

## Quick example

```bash
rails g catalyst:add_scheduler
rails db:migrate
```

Add `Catalyst::CronJob` and `Catalyst::CronJobLog` to `config.included_models`, start Sidekiq, then create a job with a name, a cron string (`@daily`, `0 2 * * *`) and a command, and click **Enable**.

## Setup

### 1. Run the scheduler generator

```bash
rails g catalyst:add_scheduler
```

### 2. Register the models

Make sure `Catalyst::CronJob` and `Catalyst::CronJobLog` are in `config.included_models`.

### 3. Migrate and start Sidekiq

```bash
rails db:migrate
bundle exec sidekiq
```

## Using cron jobs

- **Filters** — by name, status, last run time and last run status.
- **Sortable columns** — name, updated time, created time.
- **Actions** — enable, disable, run now and delete, from `Catalyst::Admin::CronJob`.
- **Logs** — each job's Logs tab lists every run with start/end times, status and output.

## Recipes

### Add a cron job

1. Open **Add Cron Job**.
2. Enter a **name**, a **cron string** and the **command** to run. Common cron presets: `@hourly`, `@daily`, `@weekly`, `@monthly`, `@yearly`.
3. Save, then click **Enable** — new jobs are disabled by default.

### Edit a cron job

Open the job's **Edit** page, change the fields and save.

### View job logs

Open the job's **Logs** tab for start/end times, status and a link to the output.

## Notes

- Catalyst's jobs use their own `ct_cron` namespace in sidekiq-cron, so they never replace or remove the host app's jobs. In the Sidekiq web UI, pick the `ct_cron` namespace on the Cron page to see them.
- Slack notifications only accept incoming webhook URLs (`https://hooks.slack.com/services/...`).
- All `ct_cron` jobs are removed from Sidekiq when Sidekiq stops; enabled jobs are re-queued automatically when it starts.
- Newly created jobs are disabled by default.

## Related

- [Generators](../reference/generators.md#add-scheduler-generator)
- [Error reporting](./error-reporting.md)
