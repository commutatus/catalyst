---
title: Feature Onboarding
sidebar_label: 🎓 Feature Onboarding
description: Guided Driver.js tours of the admin panel, listed on a Tutorials page and announced in the sidebar.
sidebar_position: 15
---

# Feature Onboarding

An onboarding is a short guided [Driver.js](https://driverjs.com) tour of a real page. Every tour is listed on the **Tutorials** page, linked from the sidebar. Your app's own tours also put a **New** badge and popover on the feature's sidebar entry until each user finishes or dismisses them.

## Quick example

Add a folder beside your Rails root:

```yaml
# onboardings/invoices/onboarding.yml
title: Invoices
description: Raise an invoice and send it to the customer.
path: ct_index_invoice_path

steps:
  - title: Your invoices
    target: "#index_records table"
  - title: Raise an invoice
    target: ".custom-action-list a[href$='/new']"
    description: Fill in the customer and the lines, then save.
```

Copy an existing folder to start, such as `onboardings/sorting/` in the gem. The targets every list page has are in [`onboardings/README.md`](https://github.com/commutatus/cm-admin/blob/main/onboardings/README.md).

## Options

| Key | Default | Description |
| --- | --- | --- |
| `title` | Humanized key | Shown on the card, the popover and the tour. |
| `description` | — | One sentence: what the user can now do. |
| `path` | — **required** | The page the tour runs on: a `ct_*` route helper, an app route helper or a literal path. If the app has no such page, the tour is hidden. |
| `category` | `General` | The heading it's listed under on the Tutorials page. Catalyst's own tours use `The basics` and `Features`. |
| `steps` | — **required** | Each has a `title`, a CSS `target` and an optional `description`. `click_on_next: true` clicks the target when the user presses Next (to open a dialog the next step points into); a selector clicks that instead. |

## Tutorials page

`/tutorials` under the engine mount lists the tours the user can take, grouped by `category`, with **Start tour**, or **Take it again** once finished. Tours on pages the user's role can't open are left out, and the sidebar link appears only when there's at least one tour.

**Catalyst AI** knows the same tours. Ask it how to do something, such as "how do I save a view?", and it answers with a link that starts the matching tour.

## Progress

Each user gets one `Catalyst::OnboardingProgress` row per tour, with `announced_at` (the popover opened or the tour started), `dismissed_at` (**Dismiss**) and `completed_at` (the last step). Each keeps its first time. Install the table with `rails catalyst:install_migrations && rails db:migrate`.

## Engine onboardings

Catalyst ships tours for its own features: **The basics** (search and filters, sorting, saved views, column settings, exporting, importing, bulk actions, global search) and **Features** (Roles & Permissions, Platform Settings, Support Tickets, API Tokens, Prompts, File Exports, File Imports, Email Unsubscriptions, Catalyst AI Conversations, Cron Jobs, Scheduled Queries). They get no New badge, so an upgrade doesn't pop announcements at users. To replace one, add a folder with the same key.

## Drafted with AI at release

The **Bump Gem** release workflow drafts the tours a release is missing. After bumping the version and before building the gem, it runs the **Feature onboarding** workflow (`.github/workflows/onboarding.yml`): Claude reads the pull requests merged since the last stable tag and writes a folder for each user-facing feature without one, following `onboardings/README.md` and `.github/prompts/onboarding_prompt.md`. It runs `.github/scripts/check_onboarding.sh`, which walks each tour in Chrome and screenshots every step. The job runs the check again and commits the tours to `main` only if it passes, so they ship in that gem; a failed run never holds up the release. It needs the `ANTHROPIC_API_KEY` secret.
