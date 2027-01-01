---
title: Catalyst AI
sidebar_label: 🧠 Catalyst AI
description: An in-app AI assistant that answers questions with MCP tools against your admin models.
sidebar_position: 10
---

# Catalyst AI

Catalyst AI is an opt-in chat assistant inside the admin panel. It answers questions with [MCP tools](./mcp-server.md) on your models, streams replies, asks clarifying questions and asks for confirmation before changing data. What you get:

- **Floating chat widget** on every admin page — history, unread badges, file attachments, Lexxy composer
- **Streaming replies** over ActionCable
- **Clarifying questions** — the assistant asks before guessing, on a card the user answers
- **Confirmed writes** — tools that change data never run until the user confirms
- **Per-role opt-in** — the `is_catalyst_ai_enabled` flag on `Catalyst::Role`
- **Cost tracking** — every LLM call recorded with tokens and cost, with limits per user
- **Permission-scoped answers** — the same role permissions and scopes as the web UI, for the asking user

## Quick example

```bash
rails generate catalyst:add_bot_conversations
rails generate catalyst:add_bot_transcriptions
rails db:migrate
```

```yaml title="rails credentials:edit"
catalyst_ai:
  api_key: sk-or-...
  transcription_api_key: sk-or-... # voice input
```

Then register the models, declare `mcp_actions` on the models it may query and enable **Catalyst AI** on a role. See [Setup](#setup).

## Setup

### 1. Generate and run the migrations

```bash
rails generate catalyst:add_bot_conversations
rails generate catalyst:add_bot_transcriptions
rails db:migrate
```

`add_bot_conversations` creates `ct_bot_conversations`, `ct_bot_messages`,
`ct_bot_artifacts`, the `ruby_llm_*` persistence tables
(`ruby_llm_models`, `ruby_llm_tool_calls`, `ruby_llm_usages`,
`ruby_llm_queued_messages`, `ruby_llm_mcp_credentials`, `ruby_llm_chat_files`,
`ruby_llm_batches`, `ruby_llm_provider_files`), and adds
`is_catalyst_ai_enabled` to `ct_roles`. `add_bot_transcriptions` (added in
v8.4.1) creates `ct_bot_transcriptions` for voice input. See the generator
reference for
[Add Bot Conversations](../reference/generators.md#add-bot-conversations-generator)
and [Add Bot Transcriptions](../reference/generators.md#add-bot-transcriptions-generator).

**Already running Catalyst AI from an earlier version?** Don't rerun
`add_bot_conversations` — run
`rails generate catalyst:add_ruby_llm_persistence && rails db:migrate`
instead. It adds the same `ruby_llm_*` tables, converts
`ct_bot_messages.role` to a string, backfills the default bot model and
links existing conversations to it, and renames message attachments from
`files` to `attachments` — update any app code that used the `files` param
or association accordingly. See
[Add Ruby LLM Persistence](../reference/generators.md#add-ruby-llm-persistence-generator).

### 2. Register the models

```ruby
# config/initializers/catalyst.rb
config.included_models = [..., Catalyst::BotConversation, Catalyst::BotMessage, Catalyst::BotTranscription, RubyLlmUsage]
```

### 3. Add your API keys

Replies and voice input each have their own endpoint and key. Both endpoints default to
[OpenRouter](https://openrouter.ai), so an app that uses it only needs the keys:

```bash
rails credentials:edit
```

```yaml
catalyst_ai:
  api_key: sk-or-...
  transcription_api_key: sk-or-...
```

| Credential                            | Environment variable                 | Default                        |
| ------------------------------------- | ------------------------------------ | ------------------------------ |
| `catalyst_ai.endpoint`                | `CATALYST_AI_ENDPOINT`               | `https://openrouter.ai/api/v1` |
| `catalyst_ai.api_key`                 | `CATALYST_AI_API_KEY`                | None                           |
| `catalyst_ai.transcription_endpoint`  | `CATALYST_AI_TRANSCRIPTION_ENDPOINT` | `https://openrouter.ai/api/v1` |
| `catalyst_ai.transcription_api_key`   | `CATALYST_AI_TRANSCRIPTION_API_KEY`  | None                           |

A credential is used before its environment variable. The **Catalyst AI Endpoint** and
**Catalyst AI Transcription Endpoint** [platform settings](#platform-settings) are used before both.

The two keys are never used for each other: without `transcription_api_key` the microphone button is hidden, even if
the same OpenRouter key would work for both.

To use another API instead, see [Use your own model endpoint](#use-your-own-model-endpoint).

### 4. Configure ActionCable

Replies stream over `Catalyst::CtBotChannel`. Make sure `config/cable.yml`
exists — Redis is recommended outside development:

```yaml
production:
  adapter: redis
  url: <%= ENV.fetch("REDIS_URL") { "redis://localhost:6379/1" } %>
```

### 5. Enable the assistant on roles

Edit each `Catalyst::Role` in the admin panel and switch on **Catalyst AI**. The
widget renders only for users whose role has the flag — and the chat
endpoints return `404` without it.

### 6. Expose models to the assistant

The assistant can only query models that declare `mcp_actions` (same
mechanism as the external [MCP Server](./mcp-server.md)):

```ruby
class Article < ApplicationRecord
  catalyst do
    mcp_actions
  end
end
```

Models without `mcp_actions` are invisible to the assistant.

### 7. (Optional) Give the assistant domain context

`config.mcp_system_prompt` doubles as the bot's system prompt — set it to
explain your data model and business semantics:

```ruby
# config/initializers/catalyst.rb
Catalyst.configure do |config|
  config.mcp_system_prompt = <<~PROMPT
    You are the Acme Platform admin assistant.
    - `assignee` is the current owner of a work item.
    - Prefer aggregate tools for counts and totals.
  PROMPT
end
```

## How it works

1. The widget renders in `layouts/catalyst` when
   `Current.user.ct_role.catalyst_ai_enabled?`. It opens on the user's most
   recent conversation (or a fresh one) inside a lazy turbo frame.
2. Sending a message creates a `Catalyst::BotMessage` (`role: :user`), which triggers
   `request_reply`: open artifacts are closed and `Catalyst::BotReplyJob` is enqueued
   for the conversation. If the conversation still has a live run claim
   (`running?`, backed by `claim_token`/`claimed_until`), the job retries
   after `Catalyst::BotReplyJob::RUN_WAIT` (15s) instead of starting a second run —
   the new message is included when the reply continues. Input queued while a
   run is in flight lives in `ruby_llm_queued_messages`; the agent's
   `around_join` hook joins those records as normal `success`/`read` user
   messages.
3. The job hands the conversation to `Catalyst::CtBotReplyService`.
   `Catalyst::BotAgent.find(conversation.id)` returns the `acts_as_chat` record with
   the agent's configuration applied — a `ruby_llm` agent connected
   in-process to `Catalyst::Mcp::Server` — so message history, pending tool
   calls and usage are read from the `ct_bot_*`/`ruby_llm_*` tables rather
   than replayed by hand. `Current.user` is set to the conversation owner, so
   every MCP tool call is scoped by the role's `index` permission for
   that user. Leftover pending questions (e.g. a confirmation card the user
   never answered) are declined, then `chat.complete` continues the run.
4. Streamed chunks carry the persisted assistant record (`chunk.message`);
   its markdown is rendered and broadcast over the signed
   `Catalyst::CtBotChannel` stream (throttled to ~4/second), and the message
   partial re-renders live until the reply finishes. `role` is a string enum
   — the widget lists only `Catalyst::BotMessage.visible` rows (`user` and
   `assistant`); internal `system` and `tool` messages appear only in the
   admin indexes, with their own badge colors.
5. If the agent calls `ask_user_question`, the pending tool call is mirrored
   on a `question` `Catalyst::BotArtifact` (its `tool_call_id` points at the
   `ruby_llm_tool_calls` row). The tool takes a `questions` array so related
   questions
   are asked together; each question's `type` must be one of
   `Catalyst::BotArtifact::QUESTION_TYPES`:
   - `single_select` — radio options plus an **Other** text box (one answer)
   - `multi_select` — checkbox options plus an optional **Other** text box
   - `text` — a text box only, for open-ended answers

   Each question also carries an `is_required` flag. Required questions must
   be answered before submitting; optional ones can be skipped and post as
   `Skipped` in the summary.

   A single question renders as one card. Several questions render as a
   stepped card — a progress bar, **Back** / **Next**, and **Submit answers**
   on the last step; **Next** (or Enter in a text box — Shift+Enter adds a
   new line) moves to the next step. Every required
   question must be answered before submitting. Submitting settles the stored
   `ask_user_question` tool call — `Catalyst::BotArtifact#settle_tool_calls` approves
   it on the rehydrated chat so the answers become its tool result — and
   posts the answers together as one user message (`Question — answer` per
   line when there is more than one question), which triggers a fresh reply.

6. `Catalyst::BotMcp` marks every MCP tool that is not read-only (`readOnlyHint: false`,
   such as create tools) with `requires_approval`. When the agent calls one,
   the run pauses: the calls (name, arguments, id) persist as
   `ruby_llm_tool_calls` rows and are mirrored on a `confirmation`
   `Catalyst::BotArtifact`, rendered as a card listing the fields with **Confirm** /
   **Cancel** buttons. When there are several writes, each one needs its own
   decision. `decide!` settles them via `settle_tool_calls` — each
   stored call is approved or declined on the chat and `chat.run_tools`
   executes or rejects it immediately, so a confirmed create happens on click
   with exactly the arguments the user reviewed. The decision also posts a
   "Confirmed" / "Cancelled" user message, which triggers the reply that
   summarizes the outcome. Sending a free-text message instead closes the
   card and the calls are declined (recorded `denied`) when the next reply
   begins — the assistant is told the user changed their mind and can ask
   what to change.
7. `ruby_llm` records each provider call in `ruby_llm_usages`, linked to the
   reply message. The request payload is only saved when
   [`catalyst_ai_save_request_payloads`](../customization/configuration.md#catalyst_ai_save_request_payloads)
   is on, without tool results. Each usage refreshes the message's
   `total_cost` (sum of its usages), which in turn refreshes the
   conversation's `total_cost` — visible per message and in the LLM Usages
   index.
8. On failure the reply is marked `failed` with a friendly error message and
   the exception is reported through `Catalyst.report_error` (`Rails.error`
   with `source: "catalyst"` — Airbrake and friends still work via their
   error subscribers).
9. Voice input uploads the recording as a `Catalyst::BotTranscription` (audio
   attached, linked to the open conversation if any) and enqueues
   `Catalyst::BotTranscriptionJob`. The job stores the transcribed text and status;
   each provider attempt is attributed to the transcription in
   `ruby_llm_usages` (via `owner:`), then the result is broadcast over the
   signed `Catalyst::CtBotTranscriptionChannel` stream. When a message is sent in that
   conversation, the transcription is linked to the `Catalyst::BotMessage`.

## Platform settings

Six admin-managed settings under the **Catalyst AI** category configure
runtime behavior (create them via
`Catalyst::PlatformSetting.add_ct_default_settings` or the Platform Settings page):

| Setting                         | Slug                              | Purpose                                                                            | Default                         |
| ------------------------------- | --------------------------------- | ---------------------------------------------------------------------------------- | ------------------------------- |
| Catalyst AI Greeting            | `catalyst-ai-greeting`            | Message shown at the start of every new chat                                       | `Hi! How can I help you today?` |
| Catalyst AI Endpoint            | `catalyst-ai-endpoint`            | Base URL of an OpenAI-compatible API to use for replies instead of OpenRouter      | Blank (OpenRouter)              |
| Catalyst AI Model               | `catalyst-ai-model`               | OpenRouter model ID (e.g. `openai/gpt-5.6`), or the endpoint's model name          | `openai/gpt-5.6-sol`            |
| Catalyst AI Queue               | `catalyst-ai-queue`               | Sidekiq queue used for `Catalyst::BotReplyJob` and `Catalyst::BotTranscriptionJob` | `default`                       |
| Catalyst AI Transcription Endpoint | `catalyst-ai-transcription-endpoint` | Base URL of an OpenAI-compatible API to use for voice input instead of OpenRouter | Blank (OpenRouter) |
| Catalyst AI Transcription Model | `catalyst-ai-transcription-model` | OpenRouter model ID, or the endpoint's model name, used to transcribe voice input  | `openai/gpt-transcribe`         |

Apps that still have these settings under their old **CT Bot** names get a migration that renames them from
`rails catalyst:install_migrations`.

## Use your own model endpoint

Replies and voice input go to OpenRouter by default. Each can use another OpenAI-compatible API instead, such as a
self-hosted model:

```yaml title="rails credentials:edit"
catalyst_ai:
  endpoint: https://llm.example.com/v1
  api_key: ... # leave out if the API needs no key
  transcription_endpoint: https://speech.example.com/v1
  transcription_api_key: ...
```

1. Set the endpoint to the API's base URL, without `/chat/completions` or `/audio/transcriptions`, and deploy. Or
   set it in the **Catalyst AI Endpoint** or **Catalyst AI Transcription Endpoint** platform setting, which needs no deploy.
2. Set **Catalyst AI Model**, or **Catalyst AI Transcription Model** for voice input, to the model name the API expects.
   The defaults are OpenRouter models, so don't leave them blank.

- A new endpoint applies from the next reply or recording, in existing chats too. To go back to OpenRouter, remove the
  endpoint, and set the key and the model back to OpenRouter's.
- Each key is only sent to its own endpoint, along with the chat or the recording. A key is sent to whichever URL
  is in its endpoint setting, so limit who can edit platform settings.
- The app server and Sidekiq must both be able to reach the endpoint. There is no fallback to OpenRouter: when the
  endpoint is down, replies fail with an error message.
- The reply model must support tool calls and streaming. The voice endpoint must accept file uploads at
  `/audio/transcriptions`, as OpenAI's does, in the format the browser records (usually WebM or MP4).
- No cost is recorded for a custom endpoint, so the cost limits don't apply to it. The message and voice limits still do.

## Limits

Limits apply to each user and are on by default. Daily limits count the last 24 hours.

| Limit                       | Default                                                      | What it limits                                             |
| --------------------------- | ------------------------------------------------------------ | ---------------------------------------------------------- |
| `tool_rounds_per_reply`     | `1000`                                                       | Times the model can ask for tools in one reply             |
| `reply_tokens`              | `16_000`                                                     | Output tokens, including thinking, in each model response  |
| `message_length`            | `20_000`                                                     | Characters in one message or typed answer                  |
| `attachments_per_message`   | `5`                                                          | Files on one message. Each file can be up to 10 MB         |
| `attachment_types`          | PNG, JPEG, GIF, WebP, PDF, text, CSV, Markdown, JSON, Word and Excel | Content types a message accepts                    |
| `messages_per_minute`       | `10`                                                         | Messages a user can send                                   |
| `messages_per_day`          | `200`                                                        | Messages a user can send, including card answers           |
| `transcriptions_per_minute` | `10`                                                         | Voice recordings a user can send                           |
| `transcriptions_per_day`    | `50`                                                         | Voice recordings a user can send                           |
| `cost_per_chat`             | `10`                                                         | Recorded cost in USD of one chat, over its whole life      |
| `cost_per_day`              | `100`                                                        | Recorded cost in USD of a user's replies and transcriptions |

Set only the ones you want to change. `nil` turns a limit off:

```ruby
# config/initializers/catalyst.rb
config.catalyst_ai_limits = {cost_per_day: 250, messages_per_minute: nil}
```

Costs are checked before each reply, so one reply can go over a cost limit. A chat over `cost_per_chat` asks the user to
start a new chat. Models with no known price record no cost, so keep the message limits on too.

## Admin views

- **Bot Conversations** — index + show (with a Messages tab) for auditing
  chats, including a rolled-up Total Cost column
- **Bot Messages** — index/show per message with Total Cost, including a Cost
  Trackings tab; internal `system`/`tool` messages show here with their own
  badge colors even though the widget hides them
- **Bot Transcriptions** — index/show per voice recording with its audio,
  text, status and Total Cost, including a Cost Trackings tab
- **Cost Trackings** — global index with provider/model filters

Permission rows for `Catalyst::BotConversation`/`Catalyst::BotMessage` appear on a role only
while Catalyst AI is enabled; disabling the flag removes them.

## Security notes

- All chat endpoints require a Catalyst-AI-enabled role and scope every
  query to `Current.user` — users can only read their own conversations.
- Channel subscriptions use stream names signed for one user, valid for 12 hours.
  Each subscription checks again that the user still has Catalyst AI. If your
  cable connection is `identified_by :current_user`, it must also be that user.
- Roles can limit **LLM Usages** to the user's own with the **User Only** scope.
  Existing permissions keep full access until you change them.
- To delete request payloads saved before they became opt-in, run
  `rails catalyst:ai:purge_request_payloads`.
- Attachment previews are served inline only for non-SVG images; everything
  else downloads as an attachment.
- The bot's data access goes through the same role permissions and scopes as
  the web UI — it cannot see or create records the asking user couldn't. Reads
  run freely; any write needs the user's explicit confirmation first.
- Replies never load images from other sites, so text stored in a record can't
  send data out on its own. Links to other sites open in a new tab and show their
  host after the link text, such as `Report (example.org)`, so a link can't hide
  where it goes. Links that aren't plain `http(s)` are shown as text. Allow images
  from more hosts with
  [`catalyst_ai_trusted_hosts`](../customization/configuration.md#catalyst_ai_trusted_hosts).

## Related

- [MCP server](./mcp-server.md)
- [Platform settings](./platform-settings.md)
- [Generators](../reference/generators.md#add-bot-conversations-generator)
