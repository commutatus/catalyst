---
title: Cron Jobs
sidebar_label: ⏰ Cron Jobs
description: Create, schedule, run and monitor cron jobs from the admin panel with Sidekiq.
sidebar_position: 7
---

# Cron Jobs

`Catalyst::CronJob` lets admins create, enable, disable, run and inspect scheduled shell commands from Catalyst. A single scheduler entry in Sidekiq checks the database every minute and runs the jobs that are due; every run is logged in `Catalyst::CronJobLog`.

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
2. Enter a **name**, a **cron string** and the **command** to run. Common cron presets: `@hourly`, `@daily`, `@weekly`, `@monthly`, `@yearly`. Pick a **time zone** (for example `Asia/Kolkata`); it defaults to `UTC`.
3. Save, then click **Enable** — new jobs are disabled by default.

### Edit a cron job

Open the job's **Edit** page, change the fields and save.

### View job logs

Open the job's **Logs** tab for start/end times, status and a link to the output.

## Notes

- Schedules live in the database (`next_run_at`), not in Redis. Restarting or stopping Sidekiq never loses or duplicates a job.
- A run missed while Sidekiq was down is skipped; the job runs again at its next scheduled time.
- Each scheduled time runs once, even with several Sidekiq processes. A run still processing after 6 hours is marked failed and notified.
- Cron strings have five fields (`minute hour day month weekday`) or a preset (`@hourly`, `@daily`, `@weekly`, `@monthly`, `@yearly`).
- Newly created jobs are disabled by default.

## Upgrading

Run `rails db:migrate` after updating Catalyst. The `add_scheduling_to_ct_cron_jobs` migration adds `time_zone` (existing jobs become `UTC`) and run tracking. Cron jobs do not run until it has run. Jobs whose cron string has six fields (with seconds) must be changed to five fields; until then they are skipped and a warning is logged.

## Related

- [Generators](../reference/generators.md#add-scheduler-generator)
- [Error reporting](./error-reporting.md)
