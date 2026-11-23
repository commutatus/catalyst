# DRE-448 — Omni-Channel Engine Flow (cm-admin)

Companion to the host-app-side doc `dre-api/docs/cm-admin/DRE-448-omni-channel-api-flow.md`.
This document covers the engine side: what the DRE-448 branch adds to cm-admin, how the
omni-channel inbox works end to end, and why each file exists.

Branch state when this was written: 7 commits on `DRE-448` (after merging `main`), plus an
uncommitted working-tree changeset that adds permission gating for the inbox.

## Commits on the branch

| Commit | What it delivered |
| --- | --- |
| `e211629f3` feat(omni-inbox) | Inbox interface, messaging composer, attachment uploads |
| `ddc783496` feat(omni-channel) | SMS channel via Twilio, hardened inbox flow |
| `4636178d1` feat(omni-channel) | Group SMS via Twilio Conversations |
| `945c3c15e` feat(omni-channel) | Send idempotency, authorization, webhook reliability |
| `e0dd62337` refactor(omni-channel) | Renamed `cm_*` models/tables to `ct_*` |
| `e774209af` merge | `main` into DRE-448 |
| `30d97b3f9` fix(omni-channel) | Review fixes for sends, status sync, membership |

Uncommitted (working tree): inbox permission gating — shared authorization gate, hidden
"Inbox" model registration, nav policy, migration/schema updates. Detailed in
[Permission gating](#permission-gating-the-uncommitted-changeset).

## What the feature is

A unified inbox in cm-admin over three messaging channels — **email (Postmark)**,
**SMS (Twilio)** and **WhatsApp (Gupshup)** — with outbound sending, inbound webhook
processing, per-agent read state, drafts, attachments, group threads, and live Turbo
updates. All persistence lives in engine-owned `ct_*` tables so any host app can mount
the feature by running one migration and filling in `config.omni_channel`.

## Data model

| Table | Purpose |
| --- | --- |
| `ct_conversations` | One thread. `channel` (email/whatsapp/sms), `identifier` (external endpoint), `sender_identifier` (business number/address), `group_key` + `provider_conversation_sid` for group SMS, polymorphic `contact`. |
| `ct_messages` | One message. `direction`, `kind` (message/system_event), `provider`, `status`, `provider_message_id` (idempotency), `cm_email_log_id` (link to email log), `sending_started_at` (atomic send claim). |
| `ct_conversation_participants` | Normalized participant rows — the single source of truth for thread membership (replaces the old JSONB snapshot column). |
| `ct_conversation_reads` | Per-agent `last_read_at` — unread counts are computed, never stored on the conversation. |
| `ct_message_drafts` | Per-user, per-channel, per-conversation composer drafts. |
| `ct_message_attachments` | Attachment metadata + Active Storage blobs (inline images rewritten to blobs too). |

Key indexes: `(channel, sender_identifier, identifier)` unique for sms/whatsapp — one
thread per business-number/endpoint pair; `(channel, group_key)` unique when present;
`(provider, provider_message_id)` unique when present — webhook retries dedupe here.

## Outbound flow

```
Composer (Stimulus omni-composer) → POST conversations#create / messages#create
  ▼
MessageSender#call                      app/services/cm_admin/omni_channel/message_sender.rb
  │  validates channel + sender identity against config.omni_channel.sender_identities
  │  normalizes recipients (email / phone via CmAdmin::Utils.normalize_phone)
  │  1:1 thread  → find-or-create CtConversation (identifier = first recipient)
  │  group thread → group_key = CtConversation.group_key_for(:sms, sender, recipients)
  │                 find-or-create by (channel, group_key), is_group = true
  │  creates CtMessage (outbound, status=queued) + participant rows + attachments
  │  enqueues SendMessageJob
  ▼
SendMessageJob                          app/jobs/cm_admin/omni_channel/send_message_job.rb
  │  atomic claim: conditional UPDATE queued → sending (+ sending_started_at)
  │  — concurrent workers or a retried job can never double-send
  ▼
Provider adapter                        lib/cm_admin/omni_channel/providers/*
  │  PostmarkAdapter (email) / TwilioAdapter (sms, group sms via Conversations API)
  │  stores provider_message_id, applies status via StatusTransitionGuard
  ▼
StatusTransitionGuard                   lib/cm_admin/omni_channel/status_transition_guard.rb
     single authority for status writes: row lock + re-read inside the transaction,
     monotonic outbound ranking queued→sending→sent→delivered→read, terminal `failed`.
     Late/duplicate/out-of-order provider events can never regress a message.
```

A reconciliation sweep (`ReconcileMessagesJob`, schedule via sidekiq-cron in the host)
re-enqueues stuck `queued` messages and reconciles stuck `sending` ones against Twilio —
never blindly resending.

## Inbound flow

All inbound providers enter through the generic webhook pipeline
(`app/controllers/cm_admin/webhooks_controller.rb` + per-provider subclasses):

1. `authenticate_webhook` — basic auth (Postmark) / signature validation (Twilio) before
   anything is recorded.
2. `log_webhook` — `CmWebhookEvent` row with dedupe on `(cm_service, event_id, event_type)`
   (unique index; `RecordNotUnique` on concurrent delivery re-reads the winner).
3. `process_webhook` — `ProcessWebhookEventJob` (5 retries, polynomial backoff) hands the
   event to the per-provider processor.

| Processor | Channel | What it does |
| --- | --- | --- |
| `InboundEmailProcessor` | email | PostmarkAdapter normalizes → skip if SID already stored → `ConversationResolver` follows In-Reply-To/References headers, else new thread → `ReplyExtractor` strips quoted chains → `InlineImageHandler` rewrites inline images to blobs → sanitized HTML → `CtMessage` (inbound, received) |
| `InboundSmsProcessor` | sms | Twilio status callbacks + inbound messages; media downloaded over basic-authed Net::HTTP; `SyncSmsStatus` maps Twilio statuses through `StatusTransitionGuard` |
| `InboundGroupSmsProcessor` | sms (group) | Twilio Conversations webhook → resolve thread by `provider_conversation_sid` → skip echoes (own outbound SIDs) → participant message |

`ContactLinker` links an identifier to a host-app record using
`config.omni_channel.contact_linking` (email fields / phone fields, dotted association
paths supported, ambiguous matches return nil — it never guesses) and stamps the resolved
contact onto the participant row.

## Live updates

`Broadcasts` (`lib/cm_admin/omni_channel/broadcasts.rb`) pushes Turbo Stream replaces of
rendered messages to `ct_conversation_<id>` and a lightweight signal to the shared
`cm_omni_inbox` stream; each client's `omni_inbox_list` Stimulus controller reloads the
list with its own filters (a shared stream can't know per-viewer filters). Gated by
`omni_channel.enabled` + `omni_channel.live_updates`.

## Permission gating (the uncommitted changeset)

The problem this changeset solves: the inbox is a **custom page** whose URL
(`cm_admin/omni_channel/inbox`) belongs to no registered cm-admin model, so the standard
permission machinery had nothing to attach to. The result was broken in both directions:
the sidebar link was hidden for *everyone* (nav check fails closed with no policy), while
the page itself was open to *everyone* (controller check was fail-open unless
`permission_model` was configured).

The fix anchors inbox access to a registered model so the Roles screen can grant it:

```
Roles screen "Inbox" card (from CmAdmin::InboxRegistration concern)
  → cm_permissions rows (ar_model_name: "CtConversation", action: index/show)
      │
      ├── controller:  OmniChannel::Authorization.allowed?(action)   ← enforcement
      └── nav:         InboxPolicy#show? → same gate                 ← visibility
```

### File by file

| File | Why it exists |
| --- | --- |
| `app/models/concerns/cm_admin/inbox_registration.rb` **(new)** | Registers `CtConversation` as a hidden cm-admin model (`visible_on_sidebar false`, display name "Inbox", actions `index`/`show` only). This is what makes the Roles screen show an "Inbox" permission card. The module is deliberately **not** named `CmAdmin::CtConversation`: a module sharing the model's name shadows the `CtConversation` constant inside `module CmAdmin`, where omni-channel code references the model bare (~20 call sites) — that shadowing caused `undefined method 'recent' for module CmAdmin::CtConversation` at runtime. |
| `app/models/ct_conversation.rb` | `include CmAdmin::InboxRegistration` — one-line wiring of the registration concern. |
| `lib/cm_admin/omni_channel/authorization.rb` **(new)** | Single source of truth for the permission rule: resolves `effective_permission_model`, fails open when no anchor exists, otherwise delegates to `CmAdmin::Authorization.allowed?`. Both the controller and the nav policy resolve through it so the rule can't drift between them. |
| `lib/cm_admin/omni_channel/configuration.rb` | `effective_permission_model`: an explicit `config.omni_channel.permission_model` wins; otherwise a registered `CtConversation` becomes the anchor. Lets hosts gate the inbox without pointing permissions at an unrelated model. |
| `app/controllers/cm_admin/omni_channel/base_controller.rb` | `authorize_omni_conversation!` now delegates to the shared gate instead of its own permission-row lookup. Action mapping: **GET → `index`** (reads), **non-GET → `show`** (sends, retries, edits, member changes) — mapped onto the two actions the Roles screen can actually grant (`create`/`update` rows cannot be granted from a role card). |
| `app/policies/cm_admin/omni_channel/inbox_policy.rb` **(new)** | Pundit-shaped adapter for nav visibility. The generic nav check (`validate_cm_path_policy`) derives a policy class from the controller path; `InboxPolicy#show?` = omni enabled + shared gate with `:index`. Without it the nav check finds no policy and fails closed — link hidden for everyone. |
| `app/helpers/cm_admin/application_helper.rb` | `validate_cm_path_policy` falls back to a path-derived policy (`cm_admin/omni_channel/inbox` → `CmAdmin::OmniChannel::InboxPolicy`) when the path has no backing cm model. Generic: any feature page can define a policy and get permission-filtered nav; pages without a policy keep the previous behavior. |
| `lib/cm_admin.rb` | `require "cm_admin/omni_channel/authorization"` — omni_channel lib files are explicitly required, not autoloaded. |
| `feature-app/db/migrate/20261028143220_create_omni_channel_tables.rb` | Adds `ct_messages.sending_started_at` (timestamp for the atomic send claim); the `cm_webhook_events` dedupe index now **deletes duplicate rows first** — adding a unique index over existing duplicates would fail; formatting normalization. |
| `feature-app/db/schema.rb` | Regenerated (column reordering; drops `cm_ai_*`, `solid_queue_*`, `cm_email_jobs` tables). Side effect of running migrations — verify before committing. |
| `feature-app/Gemfile.lock` | `twilio-ruby` added. Side effect of `bundle install` — verify before committing. |

### Design notes

- **Fail-open survives for unregistered hosts.** A host that never registers
  `CtConversation` and sets no `permission_model` keeps today's behavior (any
  authenticated admin may use the inbox). Blocking becomes the default only when the
  anchor exists — backward compatible.
- **"Show" grants operate access.** Pragmatic mapping around the Roles screen only
  exposing index/show per model card. It works, but an auditor will find it odd that a
  permission literally named "Show" authorizes sending. A follow-up could teach the
  Roles screen an "operate" action; not blocking DRE-448 on it.
- **Row-level scopes not applied yet** to conversations (noted in the controller).

## Engine file map (committed work)

**Controllers** (`app/controllers/cm_admin/omni_channel/`): `base_controller` (auth + shared
render helpers), `inbox_controller` (page), `conversations_controller` (list/show/create),
`messages_controller` (send/resend), `drafts_controller`, `members_controller` (group
membership). Webhook controllers live under `app/controllers/cm_admin/`:
`postmark_webhooks_controller`, `postmark_inbound_webhooks_controller`,
`twilio_webhooks_controller`, `twilio_conversations_webhooks_controller`.

**Services** (`app/services/cm_admin/omni_channel/`): `message_sender`,
`conversation_list` (grouped-by-contact list with aggregated unread),
`conversation_resolver` (threading rules per channel), `contact_linker`,
`inbound_email_processor`, `inbound_sms_processor`, `inbound_group_sms_processor`,
`reply_extractor`, `inline_image_handler`.

**Engine lib** (`lib/cm_admin/omni_channel/`): `configuration` (all `config.omni_channel`
options + boot-time `validate!`), `provider_registry` + `providers/{base,postmark_adapter,
twilio_adapter}` (channel adapters), `status_transition_guard`, `sync_email_status` /
`sync_sms_status` (log/webhook → message status), `broadcasts`, `authorization`.

**Models**: `ct_conversation`, `ct_message`, `ct_message_draft`,
`ct_message_attachment`, `ct_conversation_participant`, `ct_conversation_read`.

**Jobs**: `SendMessageJob`, `ProcessWebhookEventJob`, `ReconcileMessagesJob`.

**Frontend**: Stimulus controllers `omni_composer`, `omni_inbox_list`, `omni_thread`;
views under `app/views/cm_admin/omni_channel/inbox/`; styles `pages/omni_inbox_page.scss`.

**Generator**: `rails g cm_admin:add_omni_channel`
(`lib/generators/cm_admin/add_omni_channel_generator.rb` + migration template) copies the
`create_omni_channel_tables` migration into the host app — this is how dre-api got its
schema.

## Host-app integration checklist

1. `rails g cm_admin:add_omni_channel` && migrate.
2. Configure `config.omni_channel` in the initializer: `enabled`, `channels`,
   `providers` (postmark / twilio / gupshup), `default_provider`, `sender_identities`,
   `webhook_base_url`, `messaging_service_sid` / `conversations_service_sid`,
   `contact_linking`, `default_country_code`.
3. Register provider webhooks (Postmark open/click/bounce + inbound; Twilio SMS status +
   inbound; Twilio Conversations for group SMS) pointing at the engine webhook routes.
4. Optionally register `CtConversation` in the admin model list; the Roles screen then
   shows the "Inbox" card that gates the feature per role.
5. Schedule `ReconcileMessagesJob` with sidekiq-cron.
