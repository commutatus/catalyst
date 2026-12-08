---
title: Workflow Automation Implementation
description: Code-level architecture and delivery plan for Catalyst workflow automation.
---

# Workflow Automation Implementation

This document turns the Workflow Automation V1 product plan into an implementation design for Catalyst. It is a design and delivery guide, not a claim that the later phases already exist.

## Status

- Phase 1 is implemented in draft [PR #2035](https://github.com/commutatus/catalyst/pull/2035): MCP tools use shared capability services, and custom/bulk actions can explicitly opt in.
- Phases 2–9 below are planned. Their schemas and interfaces should be reviewed before implementation.
- No workflow event tracking, workflow models, executor, scheduler, Bot tools, or management interface has been added.

## Goals and boundaries

V1 lets an authorized user define an automation through CT Bot, validate and preview it, confirm publication, and inspect or retry its runs. Record events, schedules, and manual tests initiate the same versioned executor. The executor calls registered Catalyst capabilities; it does not interpret arbitrary Ruby or SQL from the workflow definition.

V1 includes create/update/destroy triggers, conditions, sequential steps, scheduled runs, existing Catalyst actions/email, execution history, retry controls, and a minimal admin interface. It excludes PostgreSQL CDC, parallel branches, loops, a visual builder, and an external integration marketplace.

## Existing foundation

Build on these current components rather than adding parallel systems:

| Existing code | Reuse |
| --- | --- |
| `app/services/catalyst/capabilities/` | Shared model and action execution from Phase 1 |
| `Catalyst::Authorization` in `lib/catalyst/authorization.rb` | Policy, scope, permission loading, and scoped record lookup |
| `Catalyst::Mcp::Filters`, `FormInput`, and `RecordSerializer` | Validated model filters, declared form fields, and safe record output |
| `Catalyst::BotMcp` and `Catalyst::BotAgent` | CT Bot's existing MCP-backed tool flow |
| `Catalyst::CronJob`, `CronJobWorker`, and Sidekiq initializer | Catalyst's current schedule/job infrastructure |
| `Catalyst.send_email`, `Catalyst::SendEmailJob`, and `Catalyst::EmailLog` | Email sending and delivery records |
| `Catalyst::WebhookEvent` and `ProcessWebhookEventJob` | A lifecycle/status reference for persisted events, not a workflow outbox |
| Rails engine migrations and generators under `lib/generators/catalyst/` | Install Catalyst-owned tables into host apps |
| Catalyst model DSL, Pundit scopes, and `config.included_models` | Admin management and authorization conventions |

Webhook events are inbound delivery records. They are not model-change events, so keep the new workflow outbox separate.

## Target architecture

```mermaid
flowchart LR
  AR[Host ActiveRecord changes] --> OUTBOX[WorkflowEvent outbox]
  CLOCK[One Sidekiq schedule tick] --> DUE[Due workflow runs]
  OUTBOX --> DISPATCH[Event dispatcher]
  DISPATCH --> RUN[Versioned WorkflowRun]
  DUE --> RUN
  BOT[CT Bot tools] --> DRAFT[Workflow draft and validator]
  DRAFT --> PUBLISHED[Published definition version]
  PUBLISHED --> DISPATCH
  PUBLISHED --> RUN
  RUN --> EXEC[Step executor]
  EXEC --> CAP[Shared Catalyst capabilities]
  CAP --> AUTH[Current actor + Pundit scopes]
  AUTH --> MODELS[Host application models]
  EXEC --> HISTORY[Step and run history]
  ADMIN[Workflow admin pages] --> HISTORY
```

The registry supplies discoverable, allowlisted operations. The validator accepts only the versioned JSON schema. Event and schedule code create runs; one executor evaluates every run. The Bot drafts and publishes definitions but never executes ad hoc Ruby or SQL.

## Runtime contracts

### Capability registry

Phase 1 exposes registered model operations and explicitly compatible custom/bulk actions through `Catalyst::Capabilities::Registry.for_model(ct_model)`. A workflow step stores an operation name, model, and JSON arguments, not a Ruby class, method, or URL.

Before each step, resolve the capability from the current registry and re-check the actor's current permissions and policy scope. Do not treat permission at publish time as permanent authorization. Keep workflow email as a named capability that calls `Catalyst.send_email`; do not call its job or SMTP directly from the interpreter.

### Definition format

Store a strict, versioned JSON document in PostgreSQL JSONB. Reject unknown keys and unsupported versions. A minimal illustration:

```json
{
  "version": 1,
  "trigger": {
    "type": "record.updated",
    "model": "Post",
    "when": {
      "all": [
        {"field": "status", "operator": "changed"},
        {"field": "status", "operator": "equals", "value": "published"}
      ]
    }
  },
  "steps": [
    {
      "id": "notify-owner",
      "action": "catalyst.send_email",
      "arguments": {"to": {"record": "author.email"}, "template": "post_published"}
    }
  ]
}
```

Interpolation is limited to documented references (event, trigger record, prior step output, and fixed literals); no Ruby evaluation, SQL fragments, constantization from user input, or unrestricted method calls. Validate models, attributes, operators, action compatibility, recipient fields, and each argument shape before publication and again when executing.

Conditions form a bounded tree of `all` / `any` groups and comparisons (`equals`, `not_equals`, `greater_than`, `less_than`, `contains`, `present`, `blank`, `changed`). Set a maximum definition size, nesting depth, step count, and execution time.

### Actor and authorization

Persist the initiating actor type/id on a run. Resolve it through the configured Catalyst user class before executing, set `Current.user`, reset request-local state after the job, and call the shared capability so permission checks use current permissions. If the actor was deleted or cannot be resolved, fail closed; do not silently run as an administrator or system user.

The current Phase 1 service uses `Current.user`; it does not yet provide tenant identity or restore a persisted actor in a job. Add that job context before event-triggered execution is enabled.

## Data model proposal

Use Catalyst-owned `ct_workflow_*` tables and install them with a Catalyst migration generator. Keep definitions, event payloads, and run snapshots as JSONB; use relational columns for status, foreign keys, time queries, and unique constraints. Exact columns and indexes belong in migration PRs and must follow the repository's migration compatibility conventions.

| Model | Proposed responsibility and important constraints |
| --- | --- |
| `Catalyst::Workflow` | Name, status (draft/active/disabled), definition JSONB, schema version, published version, schedule configuration, timezone, next/last execution time, and audit timestamps. |
| `Catalyst::WorkflowEvent` | UUID, event type, base model name, record ID, approved changes/snapshot, actor and tenant context, status, attempts, lock/processed times, and error details. |
| `Catalyst::WorkflowRun` | Workflow and immutable definition/version snapshot, trigger reference, actor/tenant context, idempotency key, status, retry timing, start/end times, and redacted result. |
| `Catalyst::WorkflowStepRun` | Run, stable step ID/position, status, attempts, idempotency key, redacted inputs/results, and start/end/error details. |

Required database guarantees:

- Unique event UUID.
- Unique run idempotency key, derived from workflow ID/version and event UUID or scheduled occurrence.
- Unique step idempotency key within a run.
- Index pending event/run status and scheduled `next_execution_at` lookups.
- Foreign keys for Catalyst-owned workflow/run relationships; event record references remain polymorphic strings so deleted records are representable.
- Size limits on snapshots and persisted step output. Redaction occurs before persistence, not only in the UI.

## Event capture and delivery

1. Add a Rails engine initializer that instruments ActiveRecord lifecycle callbacks. Register it once, and test Rails reloads and STI.
2. On create/update/destroy, insert an outbox row on the same database connection and inside the record's transaction. A rollback must remove both the record change and event. Do not promise this property from an after-commit callback that inserts a separate row.
3. Persist the base model name and record ID, not a serialized ActiveRecord object. For updates, record changed field names/values; for destroys, capture the approved pre-delete snapshot.
4. Exclude Catalyst-owned models, workflow execution internals, configured sensitive attributes, and unsupported payload types. Bound payload bytes. Never store arbitrary whole-record JSON.
5. Provide an explicit event-publish service for APIs such as `update_all` and `insert_all` that bypass callbacks; bulk callers supply safe model/IDs/changes.
6. A dispatcher claims a small batch in a short PostgreSQL transaction using `FOR UPDATE SKIP LOCKED`, marks each event processing, matches active definitions, evaluates conditions, and inserts idempotent run rows. It does not hold a database lock while executing workflow steps.
7. Queue run IDs after the transaction commits. A scheduled recovery pass reclaims stale processing rows/runs after worker crashes. Retry transient errors with bounded backoff; move permanent/over-limit failures to dead letter and retain inspectable error data.
8. Propagate a causation/run ID to workflow-generated changes. Suppress self-trigger loops and put a configurable maximum on chained workflow executions.

### Lifecycle and exclusions

Event creation must cover ordinary `save`/destroy paths while remaining inside the source transaction. Verify callback ordering and Rails 8.0/8.1 behavior before choosing callback hooks. Test transactions, rollbacks, nested transactions, STI, unchanged updates, multiple saves in one transaction, destroyed records, and Catalyst models.

The global-capture default is a security decision. The proposed implementation captures only scalar, bounded data and excludes a conservative sensitive-name list plus explicit host configuration. It should not capture attachments, encrypted payloads, or arbitrary nested associations. A host must be able to disable capture for a model and add fields to exclusions. Confirm whether workflow triggers may read only declared event fields or may also re-fetch the current record.

## Execution, failures, and side effects

The executor processes one step at a time from the immutable run definition snapshot. Persist step state before moving on, authorize at execution time, and only allow registered workflow-compatible actions. Every retry uses the same step idempotency key.

Model writes and their run/step state should share a database transaction where practical. External jobs/email cannot be atomically committed with PostgreSQL: enqueue once from after-commit state and recover unqueued runs. Do not claim exactly-once email unless the delivery provider supports an idempotency key. Otherwise document at-least-once delivery and make duplicates detectable through the existing email log.

For a test run, evaluate the same validator, trigger inputs, conditions, queries, and interpolations but do not persist model changes or deliver email. Custom Ruby blocks can have arbitrary side effects, so a compatible action must declare its dry-run behavior; skip/reject undeclared side-effecting actions rather than invoking them and hoping to roll back the database.

## Time-based triggers

Use one Catalyst-owned Sidekiq/Sidekiq-Cron tick for all active scheduled workflows, not one recurring scheduler entry per workflow. On each tick, claim due workflows, calculate and persist the next occurrence in the configured timezone, and insert the idempotent scheduled run before enqueuing it.

Support hourly, daily, selected weekdays, monthly date, and one-time occurrences. Validate invalid dates and daylight-saving gaps/overlaps. For V1, a missed schedule produces at most one run; it must not replay every missed interval. Reuse the existing `ct_cron` queue only if its worker configuration is suitable; otherwise add a dedicated workflow queue without changing existing cron behavior.

## CT Bot and management UI

Add tools to the existing `Catalyst::BotMcp` flow:

| Tool | Behavior |
| --- | --- |
| `list_workflows` | Return only workflows visible to the current user. |
| `get_workflow_capabilities` | Describe compatible triggers, models, fields, operators, and actions. |
| `create_workflow_draft` | Persist an inactive versioned JSON draft. |
| `validate_workflow` | Return structured errors and warnings; do not publish. |
| `test_workflow` | Execute the safe, non-writing preview path. |
| `publish_workflow` | Publish only after validation and explicit user confirmation. |
| `disable_workflow` | Disable future triggers without deleting history. |

Keep schemas and permission actions server-defined. A prompt is not a security boundary: server-side validation and authorization are mandatory. Do not give the model a generic “run Ruby/SQL” tool.

Build a minimal Catalyst admin interface using existing resource/model conventions: workflow list/detail, enable/disable, run list/detail, step results, audit history, and a permission-checked retry action. Reuse existing table, form, and history patterns. No drag-and-drop builder.

## Ordered stacked PR plan

Each PR should have one reviewable concern, tests, and a clear dependency. Stack each PR on the previous open PR in the series; do not manually merge/rebase branch contents. Run a cascading restack once if the base branch is merged or the stack becomes non-linear.

| Order | Scope | Depends on |
| --- | --- | --- |
| 1 | Phase 1 shared capabilities | Current draft PR #2035 |
| 2 | Phase 2 transactional event outbox, lifecycle instrumentation, explicit publish API | Phase 1 |
| 3 | Phase 4 workflow/run/step persistence, versioned validator, admin-safe state transitions | Event data contract from PR 2 |
| 4 | Phase 4 sequential executor, step/run history, idempotency and safe preview | PR 3 and Phase 1 |
| 5 | Phase 3 event claiming, conditions, event-to-run dispatch, retries/recovery/dead letter | PRs 2–4 |
| 6 | Phase 5 centralized scheduler and due-run creation | PR 4 |
| 7 | Phase 7 email capability/idempotency behavior and action compatibility checks | PRs 1 and 4 |
| 8 | Phase 6 CT Bot draft/validate/test/publish/disable tools | PRs 3, 4, 7 |
| 9 | Phase 8 management and execution-history UI | PRs 3–5 |
| 10 | Phase 9 high-volume, tenant, crash, monitoring, and security hardening | All previous PRs |

The attachment groups phases in a different order; the dependency order above puts workflow persistence/execution before the dispatcher that creates runs.

## Acceptance checks by layer

- **Outbox:** source transaction commit/rollback, callback duplication, STI, bulk publish, sensitive exclusions, and no Catalyst-internal event recursion.
- **Dispatcher:** concurrent claimers never create duplicate runs; stale claims recover; transient/permanent failure paths and dead-letter inspection work.
- **Validator/executor:** reject unknown schema/action/field/version; authorization and policy scopes apply at run time; permission revocation and actor deletion fail closed; each step is inspectable and safely retryable.
- **Triggers:** all comparison operators and nested AND/OR cases; destroyed/currently deleted records; chained workflow loop limits.
- **Schedules:** timezone and DST edges, one-time trigger, due-run concurrency, worker crash, disable/reschedule, and single-run missed-schedule policy.
- **Bot/UI:** only authorized workflows appear; draft and validation do not activate; publish requires confirmation; disable preserves run history; retry checks permission.
- **Privacy/operations:** tenant isolation where configured, no secret fields/results in stored history, snapshot limits, email duplicate behavior, queue depth/latency/failure/duration metrics, and actionable logs.

Run the engine specs under both Rails Appraisals (8.0 and 8.1). Exercise the feature app for end-to-end Bot/admin flows. Use transactional integration tests against PostgreSQL for outbox locking and `SKIP LOCKED`; mocks do not prove concurrency semantics.

## Decisions required before implementation

The current codebase has no tenant abstraction. Decide whether V1 is single-tenant-only or needs a host-supplied tenant resolver and tenant-scoped authorization; do not add a nullable tenant column and claim tenant isolation without enforcing it.

Confirm these details while reviewing the schema PR:

1. Whether event snapshots are allowlist-only per model, or whether safe-by-default snapshots plus a configurable exclusion list are acceptable.
2. Whether tenant-aware apps may enable workflows only after providing a resolver/scope integration.
3. Whether CT Bot workflow features are gated by the existing Catalyst AI setting or a separate feature flag.
4. Whether compatible custom/bulk actions need a declared dry-run contract before they can be tested.

No workflow behavior should be enabled by default until the event privacy and tenant decisions are resolved.
