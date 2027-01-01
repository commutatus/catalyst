---
title: Generators
sidebar_label: 🏗️ Generators
description: Every Catalyst Rails generator, what it creates and when to run it.
sidebar_position: 2
---

# Generators

Catalyst ships Rails generators that create the migrations, initializers and boilerplate each feature needs. Run `rails generate catalyst:install` first, then add feature generators as you need them.

## Quick Reference

| Command                                                        | Description                                                                  |
| -------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| `rails generate catalyst:setup`                                | Full setup: install, sign-in, roles, an admin user and a Users page          |
| `rails generate catalyst:deploy_buttons`                       | Adds a Deploy to Render button to the README, with its config files          |
| `rails generate catalyst:install`                              | Initial setup - creates migrations, initializer, and mounts the engine       |
| `rails generate catalyst:install_role`                         | Sets up role-based access control with permissions                           |
| `rails generate catalyst:install_user_groups`                  | Creates User Groups tables and seeds the Enable User Groups setting          |
| `rails generate catalyst:add_authentication`                   | Adds Devise authentication if no auth system exists                          |
| `rails generate catalyst:add_graphql`                          | Installs GraphQL API with types, mutations, and queries                      |
| `rails generate catalyst:add_scheduler`                        | Creates cron job and job log tables for scheduled tasks                      |
| `rails generate catalyst:add_comments_with_mentions`           | Adds commenting system with @mentions support                                |
| `rails generate catalyst:add_ct_support_ticket`                | Sets up support ticket system for customer requests                          |
| `rails generate catalyst:add_ct_platform_setting`              | Creates platform settings table for app configuration                        |
| `rails generate catalyst:add_ct_index_preference`              | Adds user-customizable column preferences for lists                          |
| `rails generate catalyst:add_cron_job_notifications`           | Creates notification system for cron job alerts                              |
| `rails generate catalyst:add_prompts_with_constants`           | Adds Lexxy rich text templates with category support                         |
| `rails generate catalyst:add_token_type_to_api_token`          | Migration to add token types to API tokens                                   |
| `rails generate catalyst:add_name_to_api_token`                | Migration to add a name field to API tokens                                  |
| `rails generate catalyst:remove_status_from_api_token`         | Drops api_tokens.status; expiry is derived from expires_at                   |
| `rails generate catalyst:hash_api_tokens`                      | Stores API tokens as digests and drops the plain-text column                 |
| `rails generate catalyst:add_unique_index_to_permissions`      | Migration to prevent duplicate permissions                                   |
| `rails generate catalyst:file_import_improvement`              | Migration to add tracking columns to file imports                            |
| `rails generate catalyst:file_export_improvement`              | Migration to upgrade file export functionality                               |
| `rails generate catalyst:add_audit_metadata_to_versions`       | Adds action_type and action_name columns to PaperTrail versions              |
| `rails generate catalyst:add_otp_requests`                     | Creates otp_requests table for OTP-based authentication                      |
| `rails generate catalyst:add_email_logs`                       | Creates the ct_email_logs table for recording Catalyst.send_email deliveries |
| `rails generate catalyst:add_email_unsubscriptions`            | Creates ct_email_unsubscriptions and adds `email_purpose` to ct_email_logs             |
| `rails generate catalyst:rename_file_import_and_export_tables` | Rename file_imports and file_exports tables                                  |
| `rails generate catalyst:add_webhook_events`                   | Creates the ct_webhook_events table for webhook logging                      |
| `rails generate catalyst:add_webhook_event_recipient`          | Adds recipient link and original_link columns to ct_webhook_events           |
| `rails generate catalyst:add_state_transitions`                | Creates the ct_state_transitions table that logs state machine moves         |
| `rails generate catalyst:ct_page_view`                         | Creates ct_page_views table for Saved Views (replaces index preferences)     |
| `rails generate catalyst:add_bot_conversations`                | Creates the tables for the Catalyst AI chat feature                          |
| `rails generate catalyst:add_bot_transcriptions`               | Creates the ct_bot_transcriptions table for Catalyst AI voice input          |
| `rails generate catalyst:add_ruby_llm_persistence`             | Upgrades an existing Catalyst AI install to RubyLLM persistence tables       |
| `rails generate catalyst:add_trackable_columns`                | Adds `created_by_id` / `updated_by_id` to models that include `Trackable`    |
| `rails generate catalyst:ct_cron_improvements`                 | Adds `notification_emails` to `ct_cron_jobs`                                 |
| `rails generate catalyst:form_draft`                           | Creates the `ct_form_drafts` table used by progressive forms                 |
| `rails generate catalyst:add_mcp_oauth`                        | Creates the OAuth tables that let MCP clients sign in without a PAT          |

## Copying All Pending Migrations

Instead of running each generator by hand, you can copy every Catalyst migration your app is missing in one command:

```bash
rails catalyst:install_migrations
```

This detects the same pending migrations the development boot warning lists ("The following Catalyst migrations may not be applied") and generates them into `db/migrate` — it does not run `db:migrate`, so you can review the files and apply them yourself. Migrations the app already has a file for are not reported as pending, templates superseded by a later migration (like `create_ct_index_preferences`, whose table `ct_page_view` drops) are left out, and templates that need generator-specific input are skipped with a hint to run their generator instead.

The boot warning appears when you start the server or console in development. It is not shown while `rails generate`, `rails destroy`, `db:` tasks or `catalyst:install_migrations` run.

The generated files are versioned so that a migration always runs after the migrations creating the tables it references or inserts into (for example `create_ct_cron_jobs` before `create_ct_cron_job_logs`). Migrations that add columns to a Catalyst table are only reported once that table exists, so on a fresh app run the task again after `rails db:migrate`.

---

## Core Generators

### Setup Generator

Takes an app with no sign-in, or with Devise, to a working admin. The [app template](../getting-started/quickstart.md) runs it for you.

```bash
rails generate catalyst:setup --path /admin
```

| Option       | Default             | Description                              |
| ------------ | ------------------- | ---------------------------------------- |
| `--path`     | `/catalyst`         | Where to mount the admin                 |
| `--email`    | `admin@example.com` | Email of the development admin user      |
| `--password` | `password`          | Password of the development admin user   |
| `--no-deploy-buttons` | | Skips the [deploy buttons](../getting-started/deploy.md) |

It runs the install and role generators and every remaining migration, creates `app/models/concerns/catalyst/admin/user.rb`, and builds the stylesheets. An app that already uses Devise keeps its own sign-in, and no admin user is created: give yourself the Admin role as the last message shows.

## Deploy Buttons Generator

**Command:**

```bash
rails generate catalyst:deploy_buttons
```

`catalyst:setup` runs this for you. Run it again after your first push, so that the button points at your repository. It reads the `origin` remote, keeps `render.yaml` and `bin/deploy-database` if they exist, and only changes the button in a README that already has it. See [Deploy](../getting-started/deploy.md).

## Install Generator

**Command:**

```bash
rails generate catalyst:install
```

**What it does:**

- Installs Action Text for rich text editing
- Creates the Catalyst initializer (`config/initializers/catalyst.rb`)
- Sets up custom JavaScript and CSS files
- Mounts the Catalyst engine in routes
- Creates migrations for the `ct_file_imports`, `ct_file_exports` and `ct_index_preferences` tables
- Installs i18n ActiveRecord for translations, with an initializer (`config/initializers/i18n_active_record.rb`) that lets the app boot before the database exists
- Runs database migrations

**Why you need it:**
This is the **essential first step** when setting up Catalyst. It creates the foundation that all other features depend on.

---

### Install Role Generator

**Command:**

```bash
rails generate catalyst:install_role
```

**What it does:**

- Installs PaperTrail's `versions` table if it doesn't exist
- Creates migration for Catalyst::Role (roles table)
- Creates migration for Catalyst::Permission (permissions table)
- Creates a default "Admin" role
- Automatically assigns all available permissions to the Admin role for all configured models

**Why you need it:**
Enable **role-based access control (RBAC)** in your admin panel. This allows you to define different user roles with specific permissions.

---

### Install User Groups Generator

**Command:**

```bash
rails generate catalyst:install_user_groups
```

**What it does:**

- Creates migrations for `ct_user_groups` and the `ct_roles_user_groups` join table
- Runs the migrations
- Seeds the default platform settings, including **Enable User Groups** (`Catalyst::PlatformSetting.add_ct_default_settings`)

**Why you need it:**

Group users and assign roles to groups. Requires `install_role` and `add_ct_platform_setting` first.

---

### Add Authentication Generator

**Command:**

```bash
rails generate catalyst:add_authentication
```

**What it does:**

- Adds Devise gem to your Gemfile
- Installs and configures Devise
- Prompts for the user model name (defaults to "user")
- Creates the user model with Devise
- Sets up application controller with authentication
- Creates authentication concern
- Creates Current model for thread-safe context
- Adds `super_admin?` method to the user model

**Why you need it:**
Use this when your application **doesn't have an authentication system** yet. It quickly sets up Devise-based authentication with Catalyst integration.

---

## Feature Generators

### Add GraphQL Generator

**Command:**

```bash
rails generate catalyst:add_graphql
```

**What it does:**

- Adds GraphQL-related gems (graphql, graphql-errors, graphql-rails_logger)
- Installs GraphQL Rails
- Creates GraphQL schema
- Sets up type directories (inputs, enums, objects)
- Creates base mutation and query classes
- Sets up model concerns
- Creates exception handling

**Why you need it:**
Enable **GraphQL API** for your application. Useful when you need a flexible API for external integrations or modern frontend frameworks.

#### Uploading files with `Attachable`

The generator copies `app/models/concerns/attachable.rb`, which attaches base64 files sent as `AttachmentInput`:

```ruby
class Document < ApplicationRecord
  include Attachable

  has_one_attached :scan

  def self.attachment_types = %i[scan]
  def self.attachment_max_size = 10.megabytes
  def self.attachment_content_types(attachment_type) = %w[image/png application/pdf]
end
```

| Class method                                | Default  | Description                                                                                        |
| ------------------------------------------- | -------- | -------------------------------------------------------------------------------------------------- |
| `attachment_types`                          | Required | The attachments that can be set through `<name>_file`                                              |
| `attachment_max_size`                       | 1 GB     | The largest file accepted, after decoding                                                          |
| `attachment_content_types(attachment_type)` | `nil`    | The content types accepted, checked against the file's own contents. `nil` accepts every type |

To change the limit for every model, define `attachment_max_size` in `ApplicationRecord`; a model's own definition wins over it.

A file that is not a valid data URI, is too large or has another type raises `ActiveRecord::RecordInvalid` with an error on the attachment. Every upload is checked before the record is saved, so `save_with_attachments` and `update!` save nothing when one is rejected.

:::danger[Update existing copies]

Copies generated by earlier versions write the upload to `tmp/` under the filename sent by the client. A filename such as `../config/initializers/x.rb` overwrites and then deletes files anywhere the app can write. Updating Catalyst doesn't change the copy in your app.

If `app/models/concerns/attachable.rb` contains `File.binwrite` or `File.open`, replace it with the [current template](https://github.com/commutatus/catalyst/blob/main/lib/generators/catalyst/templates/concerns/attachable.rb) and reapply any changes of your own. If you can't replace it yet, attach the file from memory instead:

```ruby
send(attachment_type.to_s).attach(
  io: StringIO.new(decoded_data),
  filename: File.basename(x[:filename].to_s),
  content_type: data_uri_parts[1]
)
```

Remove the lines that write, open and delete `filepath`. Apps that get `Attachable` from the `cm-graphql` gem need version 0.0.18 or later.

:::

---

### Add Scheduler Generator

**Command:**

```bash
rails generate catalyst:add_scheduler
```

**What it does:**

- Creates migration for Catalyst::CronJob (scheduled jobs)
- Creates migration for Catalyst::CronJobLog (job execution logs)

**Next steps:**

- Add `Catalyst::CronJob, Catalyst::CronJobLog` to `config.included_models` in `catalyst.rb`
- List the rake tasks and jobs it may run with [`config.cron_jobs`](../features/cron-jobs.md#registering-jobs)
- Run `rails db:migrate`
- Start Sidekiq for background job processing

**Why you need it:**
Add **cron job management** to your admin panel. Schedule and monitor recurring background jobs directly from the admin interface.

---

### Add Comments with Mentions Generator

**Command:**

```bash
rails generate catalyst:add_comments_with_mentions
```

**What it does:**

- Creates migration for Catalyst::Comment (comments table)
- Creates migration for Catalyst::UserMention (user mentions in comments)

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**
Enable **commenting with @mentions** functionality. Users can comment on records and tag other users with @mentions for notifications.

---

### Add CT Support Ticket Generator

**Command:**

```bash
rails generate catalyst:add_ct_support_ticket
```

**What it does:**

- Creates migration for Catalyst::SupportTicket
- Creates migration for Catalyst::SupportTicketEmployee (ticket assignments)
- Creates migration adding created_by to Catalyst::Comment

**Next steps:**

- Add `Catalyst::SupportTicket` to `config.included_models` in `catalyst.rb`
- Run `rails db:migrate`

**Why you need it:**
Set up a **support ticket system** within your admin panel. Manage customer support requests and assign them to team members.

---

### Add CT Platform Setting Generator

**Command:**

```bash
rails generate catalyst:add_ct_platform_setting
```

**What it does:**

- Creates migration for Catalyst::PlatformSetting (platform-wide settings)

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**
Add **platform settings management** to your admin panel. Store and manage application-wide configuration values.

---

### Add CT Index Preference Generator

**Command:**

```bash
rails generate catalyst:add_ct_index_preference
```

**What it does:**

- Creates migration for Catalyst::IndexPreference (user column preferences)
- Creates constants initializer

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**
Allow users to **customize which columns** appear in list views. Each user can save their preferred column visibility and order.

---

### Add Cron Job Notifications Generator

**Command:**

```bash
rails generate catalyst:add_cron_job_notifications
```

**What it does:**

- Creates migration for Catalyst::Notifiable (notification system)

**Next steps:**

- Run `rails db:migrate`
- Add to your models:
  ```ruby
  has_many :notifiables, as: :notifiable, dependent: :destroy
  accepts_nested_attributes_for :notifiables, allow_destroy: true
  ```

**Why you need it:**
Enable **unified notification system** for cron jobs. Send email and webhook notifications when scheduled jobs complete or fail.

---

### Add Prompts with Constants Generator

**Command:**

```bash
rails generate catalyst:add_prompts_with_constants
```

**What it does:**

- Creates migration for Catalyst::Prompt (rich text templates)
- Creates migration for ConstantMap (polymorphic associations)
- Adds Lexxy template platform setting
- Enables AI-powered slash commands in rich text editors

**Next steps:**

- Add `Catalyst::Prompt` to `config.included_models` in `catalyst.rb`
- Run `rails db:migrate`
- Ensure Lexxy gem is installed (~> 0.8)

**Why you need it:**
Add **AI-powered rich text templates** to your admin panel. Users can create reusable prompt templates with category-based filtering and access them via slash commands (`/`) in any rich text field.

---

## Migration Generators (Upgrades)

### Add Token Type to API Token Generator

**Command:**

```bash
rails generate catalyst:add_token_type_to_api_token
```

**What it does:**

- Creates migration to add token_type column to API tokens

**Why you need it:**
**Upgrade existing installations** to support different token types (e.g., read-only, read-write) for API authentication.

---

### Add Unique Index to Permissions Generator

**Command:**

```bash
rails generate catalyst:add_unique_index_to_permissions
```

**What it does:**

- Creates migration to add unique index on ct_permissions table

**Why you need it:**
**Database integrity upgrade** to prevent duplicate permission entries.

---

### File Import Improvement Generator

**Command:**

```bash
rails generate catalyst:file_import_improvement
```

**What it does:**

- Creates migration to add `action_name`, `importer_class_name`, `import_type`, and `associated_model_id` columns to the file_imports table

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**
**Upgrade existing installations** to store import metadata directly on the file import record. This enables the job processor to work without relying on runtime model lookups and provides better traceability in the file imports index and show views.

---

### File Export Improvement Generator

**Command:**

```bash
rails generate catalyst:file_export_improvement
```

**What it does:**

- Creates migration to improve file export functionality
- Runs the migration automatically

**Why you need it:**
**Upgrade existing installations** to the improved file export system with better performance and features.

---

### Add Audit Metadata to Versions Generator

**Command:**

```bash
rails generate catalyst:add_audit_metadata_to_versions
```

**What it does:**

- Creates a migration to add `action_type` and `action_name` columns to the PaperTrail `versions` table
- Adds indexes on both columns for fast audit filtering
- Checks that the `versions` table exists before generating the migration
- Only adds columns that are not already present

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

**Upgrade existing installations** to record queryable audit metadata on every PaperTrail version. Catalyst uses these columns to store which admin action (CRUD, custom action, or bulk action) triggered a change. Required for the auditing feature described in [Auditing](../features/auditing.md).

---

### Add OTP Requests Generator

**Command:**

```bash
rails generate catalyst:add_otp_requests
```

**What it does:**

- Creates migration for `otp_requests` table with columns: `otp`, `email` (citext), `expired_at`, `status`, `verified_at`, `user_id` (optional foreign key), and timestamps
- Adds an index on the `email` column
- Prints post-install instructions reminding you to add `has_many :otp_requests` to your User model

**Next steps:**

- Run `rails db:migrate`
- Add to your User model:
  ```ruby
  has_many :otp_requests, dependent: :destroy, class_name: "Catalyst::OtpRequest"
  ```
- Enable in `catalyst.rb`:
  ```ruby
  config.auth_method = :otp  # or :password, :custom
  ```

**Why you need it:**

Set up **OTP-based authentication** in your admin panel. The `otp_requests` table stores one-time codes with expiry and status tracking. Supports both user-associated OTPs and email-only OTPs (for signup flows without a user record). See [OtpAndAuth](../access-control/authentication-otp.md) for the full setup guide.

### CT Page View Generator

**Command:**

```bash
rails generate catalyst:ct_page_view
```

**What it does:**

- Enables the PostgreSQL `citext` extension if needed
- Drops the legacy `ct_index_preferences` table if it exists (data is not migrated)
- Creates the `ct_page_views` table with:
  - `owner` as a required polymorphic reference
  - `name` (`citext`, required)
  - `ar_model_name`, `associated_ar_model_name`, `visible_columns`, `hidden_columns`, `records_per_page`
  - `is_default`, plus a partial unique index allowing one default view per owner / model
  - `view_type` (integer enum: table, card, kanban)
  - `filter_params` (`jsonb`) and `sort_params` (`json`), both defaulting to `{}`

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

Powers [Saved Views](../filters-search/saved-views.md): per-user saved filters (including [Advanced Filters](../filters-search/advanced-filters.md)), sort, columns, page size, and view type. Replaces Index Preference.

---

### Add Email Logs Generator

**Command:**

```bash
rails generate catalyst:add_email_logs
```

**What it does:**

- Creates the `ct_email_logs` table used to record every `Catalyst.send_email` delivery when `config.enable_email_logging` is `true`.

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

Enable **email delivery logging** for your admin panel. This stores delivery status, recipients, failure reasons, and record associations, which is useful for auditing and debugging outgoing emails. See [Email](../features/email.md) for the full email sending API.

---

### Add Email Unsubscriptions Generator

**Command:**

```bash
rails generate catalyst:add_email_unsubscriptions
```

**What it does:**

- Creates the `ct_email_unsubscriptions` table, which records the addresses that unsubscribed from the marketing purpose.
- Adds an `email_purpose` column to `ct_email_logs`, if that table exists. The column is an enum (`transactional`, `marketing`) that defaults to `transactional`.

**Next steps:**

- Run `rails db:migrate`
- Add `Catalyst::EmailUnsubscription` to `config.included_models` to list unsubscriptions in the admin and resubscribe addresses.

**Why you need it:**

Required before upgrading. `Catalyst::EmailLog` declares the `email_purpose` enum and every logged email writes it, so sending emails fails until the column exists. It is also needed before sending emails with `email_purpose: :marketing`. See [Unsubscribe links](../features/email.md#unsubscribe-links).

---

### Rename File Import and Export Tables Generator

**Command:**

```bash
rails generate catalyst:rename_file_import_and_export_tables
```

**What it does:**

- Creates a reversible migration that renames `file_imports` to `ct_file_imports` and `file_exports` to `ct_file_exports`
- Updates persisted model names from `FileImport` and `FileExport` to `Catalyst::FileImport` and `Catalyst::FileExport` in Active Storage, PaperTrail, permissions, and index preferences

**Next steps:**

- Run `rails db:migrate`
- Replace application references to `FileImport` and `FileExport` with `Catalyst::FileImport` and `Catalyst::FileExport`

**Why you need it:**

Use this generator when upgrading an existing installation to the `Catalyst::FileImport` and `Catalyst::FileExport` model names.

---

### Add Webhook Events Generator

**Command:**

```bash
rails generate catalyst:add_webhook_events
```

**What it does:**

- Creates the `ct_webhook_events` table used to log incoming webhook events when `config.enable_webhook_processing` is `true`
- Adds columns for `ct_service` (gem-managed service enum, e.g. `postmark`), `host_service` (host-app service enum), `event_type`, `status`, `event_id`, `uuid` (auto-assigned via `SecureRandom`, unique index), `error_message`, `processed_at`, and a polymorphic `eventable` association
- Adds indexes on status, both services, event type, event ID, UUID (unique), created date, the `eventable` association, and composite service + event ID + event type lookups

**Next steps:**

- Run `rails db:migrate`
- Ensure ActiveStorage is installed and configured (`rails active_storage:install`) — webhook payloads are stored as `raw_payload` attachments

**Why you need it:**

Enable **webhook logging** for your admin panel. Incoming webhooks are persisted with their payload, status, and error information, and processed asynchronously via `ProcessWebhookEventJob`. See [Webhooks](../features/webhooks.md) for the full webhook setup guide.

---

### Add State Transitions Generator

**Command:**

```bash
rails generate catalyst:add_state_transitions
```

**What it does:**

- Creates the `ct_state_transitions` table, with polymorphic `transitionable` and `transitioned_by` associations, `state_column`, `from_state`, `to_state`, a `metadata` jsonb column and `created_at`

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

Logs every state change of models with a [state machine](../actions/state-machines.md#transition-log): who made it, when, and the values sent with it.

---

### Add Webhook Event Recipient Generator

**Command:**

```bash
rails generate catalyst:add_webhook_event_recipient
```

**What it does:**

- Adds a polymorphic `recipient` association (`recipient_type`/`recipient_id` + index) to `ct_webhook_events` — links each event to the recipient it belongs to, populated at webhook receipt by matching the payload's recipient email against the log's record
- Adds an `original_link` column — for Click events, the clicked URL, denormalized at receipt so clicks can be grouped and counted in SQL

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

For installations that already ran `add_webhook_events`. Per-recipient open/click tracking (recipient columns, Click Details, Events tab, campaign engagement metrics) depends on these columns. The migration is idempotent — it skips columns that already exist, so it is safe to run more than once.

---

### Add Name to API Token Generator

**Command:**

```bash
rails generate catalyst:add_name_to_api_token
```

**What it does:**

- Creates a migration to add a `name` string column to the `api_tokens` table
- Backfills existing records with `'Unnamed Token'` so every token is identifiable
- Drops the legacy `description` column if it exists (added by v8.2.14's `add_description_to_api_token`)

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

**Upgrade existing installations** to give every API token a mandatory, human-readable name (max 100 characters), making it easier to identify what each token is used for and to search tokens by name.

---

### Add Bot Conversations Generator

**Command:**

```bash
rails generate catalyst:add_bot_conversations
```

**What it does:**

- Creates migration for the `ruby_llm_*` persistence tables (`ruby_llm_models`, `ruby_llm_tool_calls`, `ruby_llm_mcp_credentials`, `ruby_llm_usages`, `ruby_llm_queued_messages`, `ruby_llm_chat_files`, `ruby_llm_batches`, `ruby_llm_provider_files`) that `acts_as_chat` / `acts_as_message` use to store chats, tool calls, usage and queued messages
- Creates migration for `ct_bot_conversations` (chat conversations per user, linked to a `ruby_llm_models` row, with the run-claim columns `cancelled`, `claim_token` and `claimed_until`)
- Creates migration for `ct_bot_messages` (messages with rich text content and `attachments`, a string `role` — `user`/`assistant`/`system`/`tool` — and assistant metadata columns such as thinking text, citations and finish reason)
- Creates migration for `ct_bot_artifacts` (interactive elements such as clarifying-question and confirmation cards)
- Creates migration adding `is_catalyst_ai_enabled` to `ct_roles` (per-role opt-in flag)

**Next steps:**

- Add `Catalyst::BotConversation, Catalyst::BotMessage, RubyLlmUsage` to `config.included_models` in `catalyst.rb`
- Upgrading an existing Catalyst AI install? Don't rerun this generator — run `catalyst:add_ruby_llm_persistence` instead (below)
- Run `rails db:migrate`
- Add your OpenRouter key to credentials: `catalyst_ai.api_key`, and `catalyst_ai.transcription_api_key` for voice input
- Ensure `config/cable.yml` exists (Redis adapter recommended in production) — replies stream over ActionCable
- Declare `mcp_actions` on the models the assistant may query
- Enable **Catalyst AI** on each `Catalyst::Role` that should see the widget

**Why you need it:**

Sets up **Catalyst AI** — an in-app chat widget that answers admin users' questions using your MCP-enabled models. See [Catalyst AI](../features/catalyst-ai.md) for the full feature guide.

---

### Add Bot Transcriptions Generator

**Command:**

```bash
rails generate catalyst:add_bot_transcriptions
```

**What it does:**

- Creates migration for `ct_bot_transcriptions` (voice recordings with their transcribed text, status and cost, optionally linked to a conversation and message)

**Next steps:**

- Add `Catalyst::BotTranscription` to `config.included_models` in `catalyst.rb`
- Run `rails db:migrate`

**Why you need it:**

Enables **voice input** in the Catalyst AI chat widget (added in v8.4.1). Run it after `add_bot_conversations` — on existing Catalyst AI installs and fresh installs alike. See the [v8.4.1 upgrade guide](../upgrading/v8.4.1.md).

---

### Remove Status from API Token Generator

**Command:**

```bash
rails generate catalyst:remove_status_from_api_token
```

**What it does:**

- Stamps `expires_at` with the current time on tokens stored as `expired` that would otherwise still be valid by date, so none are re-enabled
- Drops the `status` column from `api_tokens`
- The `down` migration re-adds `status` and marks tokens whose `expires_at` has passed as `expired`

**Next steps:**

- Replace `enum :status, %i[live expired]` in your `ApiToken` model with the derived scopes and methods (the Catalyst API Tokens pages call `status` and `live?`):

```ruby
scope :live, -> { where(expires_at: [nil, Time.current..]) }
scope :expired, -> { where(expires_at: ...Time.current) }

def live?
  expires_at.nil? || expires_at.future?
end

def expired?
  !live?
end

def status
  live? ? "live" : "expired"
end
```

- Run `rails db:migrate`

**Why you need it:**

Whether an API token is live is now derived only from `expires_at`. `ApiToken#status`, `#live?`, `#expired?` and the `live` / `expired` scopes are computed from it.

---

### Hash API Tokens Generator

**Command:**

```bash
rails generate catalyst:hash_api_tokens
```

**What it does:**

- Adds `token_digest` and `token_prefix` to `api_tokens` and fills them from the existing tokens, which keep working
- Replaces token values in the PaperTrail `versions` table with `[FILTERED]`
- Drops the plain-text `token` column. This can't be reverted, and servers still running the previous release reject API tokens once it has run

**Next steps:**

- Delete your own `Catalyst::ApiToken` model if you have one, or move its additions onto the gem's model
- Replace reads of `api_token.token` and any `column :token` / `field :token` with `token_prefix`. `token` is only set on the record that was just created
- Run `rails db:migrate`
- Replace tokens that may be in old database backups, which still hold them in plain text
- Review tokens that were created by someone other than their owner, and expire any you don't recognise:

```ruby
Catalyst::ApiToken.live.select do |token|
  creator = token.versions.find_by(event: "create")&.whodunnit
  creator.present? && creator != token.user_id.to_s
end
```

**Why you need it:**

`Catalyst::ApiToken` looks tokens up by digest, so a database leak doesn't expose working tokens.

---

### Add Ruby LLM Persistence Generator

**Command:**

```bash
rails generate catalyst:add_ruby_llm_persistence
```

**What it does:**

- Creates the `create_ruby_llm_records` migration for the `ruby_llm_*` persistence tables
- Creates the `add_ruby_llm_persistence_to_ct_bot` migration, which renames message `files` attachments to `attachments` and links existing conversations to the default bot model in `ruby_llm_models`

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

**Upgrade existing Catalyst AI installations** that ran `add_bot_conversations` before RubyLLM persistence was added. Fresh installs get these tables from `add_bot_conversations` and don't need it. See [Catalyst AI](../features/catalyst-ai.md).

---

### Add Trackable Columns Generator

**Command:**

```bash
rails generate catalyst:add_trackable_columns
```

**What it does:**

- Eager-loads the app and finds every model that includes `Trackable` but is missing `created_by_id` or `updated_by_id`
- Creates one migration (`add_trackable_columns_to_models`, or `_v2`, `_v3`… if one already exists) that adds the missing columns

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

Records which user created and last updated each record. See [Trackable](../features/trackable.md).

---

### CM Cron Improvements Generator

**Command:**

```bash
rails generate catalyst:ct_cron_improvements
```

**What it does:**

- Creates a migration that adds `notification_emails` to `ct_cron_jobs`
- Runs the migration automatically

**Why you need it:**

**Upgrade existing installations** so each cron job can list the emails notified about its runs. See [Cron Jobs](../features/cron-jobs.md).

---

### Form Draft Generator

**Command:**

```bash
rails generate catalyst:form_draft
```

**What it does:**

- Creates the `create_ct_form_drafts` migration

**Next steps:**

- Run `rails db:migrate`

**Why you need it:**

Progressive (multi-step) forms store each step's values in `ct_form_drafts`. See [Progressive Forms](../actions/progressive-form.md).

---

### Add MCP OAuth Generator

**Command:**

```bash
rails generate catalyst:add_mcp_oauth
```

**What it does:**

- Creates the `create_ct_oauth_tables` migration (`ct_oauth_clients`, `ct_oauth_grants`, `ct_oauth_tokens`)
- `ct_oauth_clients` holds both registered clients and clients identified by a Client ID Metadata Document, with `metadata_fetched_at` and `metadata_expires_at` tracking when a document was last fetched

**Next steps:**

- Run `rails db:migrate`
- Set `config.mcp_oauth_enabled = true`

**Why you need it:**

Lets MCP clients such as Claude connect by signing in through the browser. See [MCP Server](../features/mcp-server.md#6-optional-let-clients-sign-in-with-oauth).

---

## Recommended Setup Order

For new projects, run generators in this order:

1. `rails generate catalyst:install` - Foundation setup
2. `rails generate catalyst:add_authentication` - If no auth exists
3. `rails generate catalyst:add_otp_requests` - For OTP-based auth
4. `rails generate catalyst:install_role` - For role-based permissions
5. `rails generate catalyst:file_import_improvement` - Add tracking columns to file imports
6. Feature generators as needed (scheduler, comments, support tickets, etc.)

## Troubleshooting

**Missing models:** After running feature generators, remember to add the new models to `config.included_models` in `catalyst.rb`.

## Related

- [Installation](../getting-started/installation.md)
- [DSL reference](./dsl-methods.md)
- [Upgrade guides](../upgrading/index.md)
