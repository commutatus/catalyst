---
title: Cron Jobs
sidebar_label: ⏰ Cron Jobs
description: Create, schedule, run and monitor cron jobs from the admin panel with Sidekiq.
sidebar_position: 7
---

# Cron Jobs

`Catalyst::CronJob` lets admins create, enable, disable, run and inspect scheduled rake tasks and job classes from Catalyst. Developers list what may run in code, and admins choose from that list. Jobs run on Sidekiq through `sidekiq-cron`, and every run is logged in `Catalyst::CronJobLog`.

## Quick example

```bash
rails g catalyst:add_scheduler
rails db:migrate
```

Add `Catalyst::CronJob` and `Catalyst::CronJobLog` to `config.included_models`, list what may run:

```ruby
Catalyst.configure do |config|
  config.cron_jobs.register_rake "reports:daily"
end
```

Start Sidekiq, then create a job with a name, a cron string (`@daily`, `0 2 * * *`) and one of the listed jobs, and click **Enable**.

## Setup

### 1. Run the scheduler generator

```bash
rails g catalyst:add_scheduler
```

### 2. Register the models

Make sure `Catalyst::CronJob` and `Catalyst::CronJobLog` are in `config.included_models`.

### 3. Register the jobs

See [Registering jobs](#registering-jobs).

### 4. Migrate and start Sidekiq

```bash
rails db:migrate
bundle exec sidekiq
```

## Registering jobs

Only registered jobs can be selected, saved or run. Register them in `config/initializers/catalyst.rb`:

```ruby
Catalyst.configure do |config|
  config.cron_jobs.register_rake "reports:daily", "invoices:remind[overdue]"
  config.cron_jobs.register :retention, "RetentionJob"
  config.cron_jobs.register :weekly_digest, "DigestJob", args: ["weekly"]
end
```

| Method                           | Runs                                                                                                              |
| -------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| `register_rake(*tasks)`          | `bundle exec rake <task>`, without a shell. Task arguments are part of the name, so each combination is listed.     |
| `register(key, job, args: [])`   | An Active Job or Sidekiq job class, given as a string, inside the cron worker. `args` come from code, not from the admin. A failed run is logged as failed and waits for the next schedule: `retry_on` doesn't enqueue a retry. |

Register only tasks that are safe for anyone who can manage cron jobs. Rails ships destructive ones such as `db:drop`.

Catalyst registers `catalyst:form_draft_cleanup` itself, which deletes expired [progressive form](../actions/progressive-form.md) drafts.

A job that isn't registered doesn't run. Its log is marked failed with the reason, and its failure notifications are sent.

## Upgrading existing apps

Cron jobs used to accept any shell command. Saved commands that aren't registered **stop running** after the upgrade, so register them before you deploy.

1. List the active commands in production, in the Rails console of the version you run now. Use `CmCronJob` instead on versions before v10:

   ```ruby
   Catalyst::CronJob.active.pluck(:name, :command)
   ```

2. Register each rake task with `register_rake`, leaving out `bundle exec rake`. The saved jobs don't need to change: `bundle exec rake reports:daily` matches the registered `reports:daily`. `rake`, `bin/rake`, `rails` and `bin/rails` work too, and so does setting `RAILS_ENV` to the app's own environment.

3. Move anything else to a rake task or a job class, register it, and select it on the cron job after deploying:

   | Saved command                                       | Change                                                        |
   | --------------------------------------------------- | ------------------------------------------------------------- |
   | `bundle exec rake reports:daily`                    | `register_rake "reports:daily"`                               |
   | `bin/rails runner 'RetentionJob.perform_later'`     | `register :retention, "RetentionJob"`                         |
   | `pg_dump ...`, `curl ...`, several commands, pipes  | Put it in a rake task, then `register_rake`                   |
   | `KEY=value bundle exec rake reports:daily`          | Use a task argument, `reports:daily[value]`, or a job's `args` |
   | Catalyst's own "Clean expired form drafts"          | Nothing                                                       |

4. With the new version installed and a copy of production's data, or on production right after deploying, check that nothing is left:

   ```bash
   bin/rails catalyst:cron_jobs
   ```

   It lists the jobs that aren't registered, prints the `register_rake` line they need, and exits with an error when an active job would stop running.

5. Update seeds or migrations that create cron jobs with other commands. `Catalyst::CronJob` rejects a command that isn't registered.

## Using cron jobs

- **Filters** — by name, status, last run time and last run status.
- **Sortable columns** — name, updated time, created time.
- **Actions** — enable, disable, run now and delete, from `Catalyst::Admin::CronJob`.
- **Logs** — each job's Logs tab lists every run with start/end times, status and output.

## Recipes

### Add a cron job

1. Open **Add Cron Job**.
2. Enter a **name**, a **cron string** and the **job** to run. Common cron presets: `@hourly`, `@daily`, `@weekly`, `@monthly`, `@yearly`.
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
