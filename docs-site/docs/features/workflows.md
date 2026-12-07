---
title: Workflows
sidebar_label: 🔁 Workflows
description: Scheduled reports that users or Catalyst AI create from data, run as their owner and deliver by email or in app.
sidebar_position: 14
---

# Workflows

A workflow is a scheduled report stored as data in `Catalyst::Workflow`. Users create one from the admin panel, or by
asking Catalyst AI something like *"send me the published blog posts every Thursday at 9am"*. Every run reads one model
through its index page's filters and columns, **as the workflow's owner**, and delivers the result to that owner.

Unlike [cron jobs](./cron-jobs.md), a workflow contains no code: each setting is checked against fixed lists and the
model's own index page, so anyone with permission can create one without being able to run commands on the server.

## Quick example

```bash
rails g catalyst:add_workflows
rails db:migrate
```

Add `Catalyst::Workflow, Catalyst::WorkflowRun, Catalyst::WorkflowVersion` to `config.included_models`, grant roles the
Workflow permissions, and restart Sidekiq. Then ask Catalyst AI for a report, or add one by hand:

```json
{
  "target_model": "BlogPost",
  "steps": [
    {"kind": "query", "filters": {"status": ["published"]}, "relative_dates": {"published_at": "last_7_days"},
     "columns": ["title", "published_at"], "sort_column": "published_at", "limit": 200},
    {"kind": "condition", "when": "rows_present"},
    {"kind": "deliver", "channel": "email", "subject": "Published this week"}
  ]
}
```

with the schedule `0 9 * * 4` and time zone `Asia/Kolkata`.

## Steps

| Kind        | What it does                                                                                    | Settings                                                                                       |
| ----------- | ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| `query`     | Reads records inside the owner's index permission scope. Must be the first step.                | `filters`, `relative_dates`, `columns`, `sort_column`, `sort_direction`, `limit` (max 500)     |
| `condition` | Stops the run (recorded as *skipped*) unless the count matches.                                 | `when`: `rows_present`, `rows_absent`, `count_at_least`, `count_at_most`; `value`              |
| `deliver`   | Sends the records to the owner. A workflow needs at least one.                                  | `channel`: `email` or `in_app`; `subject`, `intro`, `rows_shown` (max 100)                     |

- `filters`, `columns` and `sort_column` take the names the model's index page defines. Catalyst AI gets them from the
  `workflow_options` MCP tool.
- `relative_dates` are resolved on every run: `today`, `yesterday`, `last_7_days`, `last_30_days`, `this_week`,
  `last_week`, `this_month`, `last_month`.
- `in_app` posts the report as a Catalyst AI conversation and needs [`add_bot_conversations`](../reference/generators.md).

## Scheduling

- `cron_string` is a five-field cron expression evaluated in `time_zone`, so 9am stays 9am across daylight-saving
  changes. Presets such as `@weekly` work too. Workflows can't run more often than hourly.
- One Sidekiq Cron entry, `catalyst_workflow_dispatcher`, runs every minute on the `ct_workflows` queue and books the
  workflows that are due. It is scheduled when Sidekiq starts, alongside cron jobs.
- Runs execute on the `catalyst_workflows` capsule (concurrency 2, or `CATALYST_WORKFLOW_CONCURRENCY`).

## How runs behave

- **Runs as the owner.** Each run loads the owner's role and reads through `policy_scope`, so a workflow never sees
  more than its owner can. If the owner loses access, the run fails with a clear message.
- **Re-checked every time.** The definition is validated again before each run. A filter or column later removed from
  the index page fails the workflow instead of exposing it.
- **Once per scheduled time.** A unique index on `(workflow_id, scheduled_for)` and an atomic claim make duplicate
  dispatches and repeated Sidekiq deliveries harmless. Runs are never retried automatically, so a report is never sent
  twice.
- **Missed runs are skipped.** After an outage or a pause, the next run is counted from now: no backlog of reports.
- **Failures.** The owner is emailed on the first failure. After 3 failures in a row the workflow is *auto paused*
  and the owner is emailed again. Resume it from the workflow page.
- **Recovery.** Runs whose job was lost are pushed again after 10 minutes. Runs stuck *running* for an hour are failed.
- **Versions.** Changing the steps creates a read-only `Catalyst::WorkflowVersion`; every run records the version it
  used. Only the owner can change a workflow's schedule or steps. Others with permission can pause, resume or run it.

## Catalyst AI

With MCP enabled on the model (it is by default), Catalyst AI gets:

| Tool                                                    | Purpose                                                                              |
| ------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| `workflow_options`                                      | Step kinds, and the filters, columns and sorts a query may use on a model.           |
| `workflow_preview`                                      | Dry run: count, sample rows, who would receive what, and the next run times.         |
| `workflow_create` / `workflow_update`                   | Save the workflow (the user approves, as for every write tool).                      |
| `workflow_pause_workflow`, `workflow_resume_workflow`, `workflow_run_workflow_now` | The same actions as the workflow page.                     |

Recipients can't be configured: a report always goes to its owner, so one chat message can't set up a recurring
export to someone else.

## Related

- [Cron jobs](./cron-jobs.md)
- [MCP server](./mcp-server.md)
