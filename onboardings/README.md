# Onboardings

Each folder here teaches one Catalyst feature to the people using the admin panel with a **guided tour** of its page (Driver.js). Every tour is listed on the **Tutorials** page (`/tutorials`, linked from the sidebar). A host app's own tours also get a **New** badge on the feature's sidebar entry.

Host apps use the same format in their own `onboardings/` folder, beside the Rails root.

```
onboardings/
└── scheduled-queries/        # the key: kebab-case, unique
    └── onboarding.yml        # the tour
```

Start one by copying an existing folder, such as `sorting/`, or label a pull request `onboarding` to have AI draft it (see [the workflow](#drafting-with-ai)).

## onboarding.yml

```yaml
title: Scheduled Queries
description: Get a report or an email on a schedule, set up by asking Catalyst AI.
path: ct_index_ct_scheduled_query_path
category: Features

steps:
  - title: Your scheduled queries
    target: "#index_records table"
    description: Each query runs on its own schedule.
  - title: Open column settings
    target: ".column-btn"
    click_on_next: true
    description: This button opens the column settings.
```

| Key | Required | What it does |
| --- | --- | --- |
| `title` | no | Shown on the Tutorials card and the tour. Defaults to the key, humanized. |
| `description` | yes | One sentence, in the reader's words: what they can now do. |
| `path` | yes | The page the tour runs on: a `ct_*` engine route helper (`ct_index_<model>_path`), an app route helper, or a literal path (`/catalyst/reports`). If the app doesn't have that page, the onboarding is hidden, so a folder can ship before its feature is installed. |
| `category` | no | The heading it's listed under on the Tutorials page: `The basics` for tools every list page has, `Features` for a feature's own page. Defaults to `General`. |
| `steps` | yes | At least one tour step, in order. |

Each step has a `title`, a CSS `target` on the `path` page and an optional `description`. Add `click_on_next: true` to click the target when the user presses Next (to open a dialog the next step points into), or give a selector to click instead. A target that isn't on the page shows the step in the middle of the screen, so check each one exists.

Targets that are on every list page:

| Target | Element |
| --- | --- |
| `#index_records table` | The table of records |
| `[data-filter-target='searchInput']` | The search box |
| `.filters-bar` | Search and filters |
| `.column-btn` | Column settings (opens `#columnActionModal`) |
| `.custom-action-list a[href$='/new']` | The Add button |

## Drafting with AI

Label a pull request `onboarding`, or run the **Feature onboarding** workflow by hand with a pull request number. Claude reads the change and writes the folder following this README. It then runs `.github/scripts/check_onboarding.sh <key>`, which checks the format, walks the tour in Chrome and screenshots each step, looks at the screenshots, and fixes any step that highlights the wrong element. The job runs the script again and pushes the folder only if it passes; otherwise it comments on the pull request and pushes nothing. The step screenshots are in the run's artifacts. The instructions Claude follows are in `.github/prompts/onboarding_prompt.md`.

Run the same script yourself after changing a tour: `.github/scripts/check_onboarding.sh manage-columns`.
