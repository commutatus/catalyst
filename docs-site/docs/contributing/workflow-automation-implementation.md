---
title: Workflow Automation Implementation
description: Code-level architecture and delivery plan for Catalyst workflow automation.
---

# Workflow Automation Implementation

This document turns the Workflow Automation V1 product plan into an implementation design for Catalyst. It is a design and delivery guide, not a claim that the later phases already exist.

## Status

- Phase 1 is implemented in draft [PR #2035](https://github.com/commutatus/catalyst/pull/2035): MCP tools use shared capability services, and custom/bulk actions can explicitly opt in.
- Phase 2 event capture and the transactional outbox are implemented in draft [PR #2039](https://github.com/commutatus/catalyst/pull/2039). Phases 3–9 remain planned.
- Event dispatch, workflow models, executor, scheduler, Bot tools, and management interface are not part of Phase 2.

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

### Related in-flight work

Two open draft PRs already cover adjacent layers: [shared scheduler PR #2024](https://github.com/commutatus/catalyst/pull/2024) and [scheduled workflows PR #2018](https://github.com/commutatus/catalyst/pull/2018), which is based on #2024. PR #2018 adds the `Catalyst::Workflow`, version, run, and step-run models, scheduled report execution, MCP tools, and basic management pages. It does not add ActiveRecord lifecycle capture or event triggers.

Treat these as existing in-flight code, not as mainline dependencies. Keep the Phase 2 event outbox independent, and do not introduce a second `Catalyst::Workflow` schema; later model, scheduler, Bot, and UI work must extend or reconcile with PRs #2018/#2024 before implementation.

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

Install Catalyst-owned `ct_workflow_*` tables with a Catalyst migration generator. The Phase 2 addition is `Catalyst::WorkflowEvent`; existing draft PR #2018 already defines workflow, version, run, and step-run records. Extend those records when integrating the draft rather than adding duplicate tables. Keep event data JSONB and use relational columns for status, time queries, and unique constraints.

| Model | Proposed responsibility and important constraints |
| --- | --- |
| `Catalyst::WorkflowEvent` | UUID, event type, base model name, record ID, allowlisted field changes, actor context, status, attempts, lock/processed times, and error details. |
| Existing workflow/run models | PR #2018 provides `Catalyst::Workflow`, `WorkflowVersion`, `WorkflowRun`, and `WorkflowStepRun`; extend them for the final V1 definition and event-run contract. |

Required database guarantees:

- Unique event UUID.
- Unique run idempotency key, derived from workflow ID/version and event UUID or scheduled occurrence.
- Unique step idempotency key within a run.
- Index pending event/run status and scheduled `next_execution_at` lookups.
- Foreign keys for Catalyst-owned workflow/run relationships; event record references remain polymorphic strings so deleted records are representable.
- Size limits on snapshots and persisted step output. Redaction occurs before persistence, not only in the UI.

## Event capture and delivery

1. Register lifecycle callbacks once from the existing ActiveRecord load hook, and test Rails reloads and STI.
2. Capture events only for models explicitly configured in `workflow_event_fields`. On create/update/destroy, insert an outbox row on the same database connection and inside the record's transaction. A rollback must remove both the record change and event. Do not promise this property from an after-commit callback that inserts a separate row.
3. Persist the base model name and record ID, not a serialized ActiveRecord object. For updates, record only changed allowlisted field names/values; for destroys, capture only allowlisted pre-delete values.
4. Exclude Catalyst-owned models and encrypted fields. Accept scalar values only and cap each payload at 16,384 bytes. An oversized callback payload rolls back its source write; the explicit publisher returns an error.
5. Use the explicit event-publish service for callback-bypassing writes; bulk callers supply safe model/IDs/changes.

Host apps should run the add_workflow_events generator and migrate before enabling capture. Catalyst::WorkflowEventPublisher applies the same allowlist and scalar filtering to direct events and returns a stable success/errors/event result.
6. A dispatcher claims a small batch in a short PostgreSQL transaction using `FOR UPDATE SKIP LOCKED`, marks each event processing, matches active definitions, evaluates conditions, and inserts idempotent run rows. It does not hold a database lock while executing workflow steps.
7. Queue run IDs after the transaction commits. A scheduled recovery pass reclaims stale processing rows/runs after worker crashes. Retry transient errors with bounded backoff; move permanent/over-limit failures to dead letter and retain inspectable error data.
8. Propagate a causation/run ID to workflow-generated changes. Suppress self-trigger loops and put a configurable maximum on chained workflow executions.

### Lifecycle and exclusions

Event creation must cover ordinary `save`/destroy paths while remaining inside the source transaction. Verify callback ordering and Rails 8.0/8.1 behavior before choosing callback hooks. Test transactions, rollbacks, nested transactions, STI, unchanged updates, multiple saves in one transaction, destroyed records, and Catalyst models.

V1 is opt-in: no model event is captured until the host explicitly allowlists fields for that model. Trigger conditions can read only those event fields; they cannot fetch other record fields as an implicit fallback. Only scalar values are stored, with payload byte limits; attachments, encrypted fields, and nested associations are never copied. Catalyst-owned models are always excluded.

Example host configuration:

```ruby
Catalyst.configure do |config|
  config.workflow_automation_enabled = true
  config.workflow_event_fields = {"Post" => %i[status]}
end
```

Both settings default to disabled/empty. Hosts must consciously enable the feature and select event fields; adding a field to this allowlist is a data-sharing decision.

## Execution, failures, and side effects

The executor processes one step at a time from the immutable run definition snapshot. Persist step state before moving on, authorize at execution time, and only allow registered workflow-compatible actions. Every retry uses the same step idempotency key.

Model writes and their run/step state should share a database transaction where practical. External jobs/email cannot be atomically committed with PostgreSQL: enqueue once from after-commit state and recover unqueued runs. Do not claim exactly-once email unless the delivery provider supports an idempotency key. Otherwise document at-least-once delivery and make duplicates detectable through the existing email log.

For a test run, evaluate the same validator, trigger inputs, conditions, queries, and interpolations but do not persist model changes or deliver email. V1 preview evaluates read-only capabilities and rejects/skips write, email, and custom/bulk actions rather than invoking code with unknown side effects.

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
| 3 | Phase 3 event claiming, conditions, event-to-run dispatch, retries/recovery/dead letter | PR 2 and workflow/run models from PR #2018 |
| 4 | Phase 4 extend workflow definitions/execution for the V1 action contract; preserve idempotency and safe preview | Phase 1, PR #2018, and PR 3 |
| 5 | Phase 5 use the shared schedule infrastructure; reconcile PR #2018's dispatcher with PR #2024 | PRs #2018 and #2024 |
| 6 | Phase 6 extend CT Bot tools for event triggers, draft/validate/test/publish/disable | PRs 3–5 |
| 7 | Phase 7 reuse Catalyst email and compatible actions with explicit duplicate-delivery behavior | Phase 1 and PR 4 |
| 8 | Phase 8 extend the existing workflow management/history pages | PRs 3–6 |
| 9 | Phase 9 high-volume, single-tenant boundary, crash, monitoring, and security hardening | All previous layers |

The attachment groups phases in a different order. This delivery order uses the in-flight workflow records and puts event dispatch after its outbox and run-model dependencies.

## Acceptance checks by layer

- **Outbox:** source transaction commit/rollback, callback duplication, STI, bulk publish, sensitive exclusions, and no Catalyst-internal event recursion.
- **Dispatcher:** concurrent claimers never create duplicate runs; stale claims recover; transient/permanent failure paths and dead-letter inspection work.
- **Validator/executor:** reject unknown schema/action/field/version; authorization and policy scopes apply at run time; permission revocation and actor deletion fail closed; each step is inspectable and safely retryable.
- **Triggers:** all comparison operators and nested AND/OR cases; destroyed/currently deleted records; chained workflow loop limits.
- **Schedules:** timezone and DST edges, one-time trigger, due-run concurrency, worker crash, disable/reschedule, and single-run missed-schedule policy.
- **Bot/UI:** only authorized workflows appear; draft and validation do not activate; publish requires confirmation; disable preserves run history; retry checks permission.
- **Privacy/operations:** tenant isolation where configured, no secret fields/results in stored history, snapshot limits, email duplicate behavior, queue depth/latency/failure/duration metrics, and actionable logs.

Run the engine specs under both Rails Appraisals (8.0 and 8.1). Exercise the feature app for end-to-end Bot/admin flows. Use transactional integration tests against PostgreSQL for outbox locking and `SKIP LOCKED`; mocks do not prove concurrency semantics.

## V1 tenant boundary

The current codebase has no tenant abstraction. V1 is single-tenant-only: do not add a nullable tenant column or represent event capture as tenant isolation. A host application with tenant-shared records must keep workflow automation disabled until a future design adds and tests a tenant resolver and tenant-scoped authorization.

The workflow feature and event capture both default off. Preview never executes mutating or custom actions. These defaults keep data capture and external side effects opt-in while the first implementation lands.
