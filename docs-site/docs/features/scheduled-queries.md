---
title: Scheduled Queries
sidebar_label: 🔁 Scheduled Queries
description: Run MCP queries on a schedule from the admin panel — created by the CT bot, executed by Sidekiq, or as a recurring Excel export.
sidebar_position: 20
---

# Scheduled Queries

`Catalyst::ScheduledQuery` runs a saved chain of MCP tool calls on a cron schedule without an LLM. The CT bot creates a query once (steps and schedule); Sidekiq executes it automatically and every run is logged in `Catalyst::ScheduledQueryLog`.

## Workflow

```mermaid
flowchart TD
    User[User] -->|"email me overdue invoices at 9am daily"| Bot[CT Bot]
    Bot -->|scheduled_query_create| SQ[(ScheduledQuery)]
    SQ -->|cron 0 9 * * *| Scheduler[Sidekiq Scheduler]
    Scheduler -->|due| Job[ScheduledQueryRunJob]
    Job -->|runs each step's MCP tool as the creator| Tool{step tool}
    Tool -->|billing_invoice_list, ..._get, ..._aggregate| Log[(Run Log)]
    Tool -->|file_export_create| Export[FileExport job]
    Export -->|xlsx download link| Email[Email to the creator]
    Tool -->|send_email, using earlier results| Email
    Export --> Log
```

## Quick example

1. Run `rails g catalyst:add_scheduled_queries && rails db:migrate`, then add `Catalyst::ScheduledQuery` and `Catalyst::ScheduledQueryLog` to `config.included_models`.
2. Start Sidekiq — the engine loads every query's schedule on boot.
3. Ask the CT bot: *"email me overdue invoices every morning at 9"* — it creates the query via `scheduled_query_create`.
4. Every day at 9:00 the tool runs as the query's creator and the result is logged in the Logs tab. Runs send no notifications; only export queries email, and only the Excel file.

## Query fields

| Field | Description |
| ----- | ----------- |
| `name` | Unique query name. |
| `steps` | Tools to run in order, up to 5: `[{"tool": "user_list", "arguments": {...}}, ...]`. A tool is a read-only `_list`, `_get` or `_aggregate` tool, `file_export_create` or `send_email`; other write tools are rejected. `per_page` is capped at 100. |
| `cron_string` | Schedule — `@daily`, `0 9 * * *`, etc. Shown to clients as a plain-language schedule with its timezone. |
| `workflow` | Optional client-friendly Mermaid flowchart shown on the query's page; without it the page draws one from the fields above. |

## Chained steps

Later steps can use earlier results through `{{steps.N.path}}` placeholders. `N` counts from 1 and the path digs
into the step's result by key, or by index for lists. A daily admin users report emailed to you:

```json
[
  {"tool": "user_list", "arguments": {"filters": {"ct_role_id": "1"}, "per_page": 100}},
  {"tool": "send_email", "arguments": {
    "subject": "{{steps.1.pagination.total_count}} admin users today",
    "body": "<p>Admin users:</p>{{steps.1.data}}",
    "cc": ["ops@example.com"]
  }}
]
```

| Placeholder | Becomes |
| ----------- | ------- |
| `{{steps.1.pagination.total_count}}` | A single value, e.g. `12`. |
| `{{steps.1.data.0.email}}` | A field of one record. |
| `{{steps.1.data}}` | The whole list, one line per record. |

Values in `send_email`'s `body` are HTML-escaped and joined with `<br>`, so record data can't inject markup.
`send_email` always mails the query's creator; add others with `cc`. A run stops at the first failing step, and
the log shows each step's result under a `Step N · tool` heading.

## Recurring Excel exports

A `_list` step returns one page of results (up to 100). To send the **whole** result set, use a
`file_export_create` step — the File Export model's own MCP create tool:

```json
[
  {"tool": "file_export_create", "arguments": {
    "associated_model_name": "Billing::Invoice",
    "filters_json": "{\"status\": \"overdue\"}",
    "sort_column": "created_at",
    "sort_direction": "desc"
  }}
]
```

Each run creates a `Catalyst::FileExport` as the query's creator. It exports every matching record with all
exportable columns, builds the `.xlsx` in the background and emails a download link (valid for a day) to the
creator. The run log keeps the File Export record. The creator needs create permission on File Exports and
export permission on the model; otherwise the run fails with the reason in its log.

It and `send_email` are the only write tools a step may run, because neither changes data: both just email the
creator. `filters_json` supports the model's index filters; free-text `search` is ignored.

## Related MCP tools

- `scheduled_query_list` / `get` / `create` / `update` — the bot manages queries with these.
- `file_export_create` — the File Export model's own create tool starts a background Excel export, e.g. `file_export_create(associated_model_name: "Billing::Invoice", filters_json: '{"status": "overdue"}')`. The file is emailed to whoever creates it, plus any app users listed in `cc`.
- `send_email` — send an email to yourself through the platform email system.

## Related

- [Cron Jobs](./cron-jobs.md)
- [MCP Server](./mcp-server.md)
- [Email](./email.md)