# Draft feature onboardings for a release

A Catalyst release is about to be built. You write the onboardings for the features it adds: short guided tours of their pages. People using the admin panel, not developers, follow them. The format is in `onboardings/README.md`: read it first and follow it exactly.

## 1. Find the features

- List what was merged in the range the task names with `git log --oneline <range>`, and read each merged pull request with `gh pr view <number>` and `gh pr diff <number>` (the number is in the merge commit).
- A feature needs a tour if it adds or visibly changes something people do in the admin panel: a new model page, a new action, a new control on list pages. Internal refactors, specs, CI, docs-only and developer-facing changes don't.
- If `onboardings/` already has a folder that covers the feature, leave it. If the feature changed what an existing tour shows, update that folder instead of adding another.
- Follow the steps below once per feature that needs a tour. If none does, write that to the summary file and stop.

## 2. Choose the folder

Write `onboardings/<key>/onboarding.yml` at the repository root. `<key>` is the feature's name in kebab-case, e.g. `scheduled-queries`.

## 3. Write onboarding.yml

- `path`: the page the tour runs on. A model's list page is `ct_index_<route key>_path`: `Catalyst::ScheduledQuery` → `ct_index_ct_scheduled_query_path`, an app model `Invoice` → `ct_index_invoice_path`. Use a literal path (`/catalyst/reports`) for other pages.
- `category`: `Features` for a feature with its own page, `The basics` for a tool every list page has.
- 2 to 5 steps, in the order someone would use the feature. Each `target` must exist on the `path` page: use the list-page targets in the README, or a selector you found with Grep in `app/views/`, `app/components/` or the model's `catalyst do` block. Never invent a selector. If a step needs a dialog open, add `click_on_next: true` to the step that opens it.
- Titles are 2 to 4 words; descriptions are one plain sentence. Take button, tab and field names from the code (`display_name`, `label`, `tab` titles) exactly as shown on screen. No code, class names or routes.

## 4. Check it yourself

- Re-read the file against the README.
- Run `.github/scripts/check_onboarding.sh <key>`. It checks the format, then opens the `path` page in Chrome, walks the tour and fails on any step that doesn't highlight its `target`.
- It saves a screenshot of every step to `feature-app/artifacts/onboarding_tours/<key>/`. Open each one with Read and confirm the highlighted element is the one the step's title and description talk about, and that the popover text reads well next to it. A passing check only proves the selector exists, not that it's the right element.
- Fix whatever fails or looks wrong and run the script again, until it passes and every screenshot is right. If after three tries a step still can't target the right element, remove that step and say why in the summary.

## 5. Commit and write the summary

- Commit each folder on its own: `git add onboardings/<key>` and `git commit -m "docs(onboarding): add the <key> onboarding"` (or "update"). Don't push: the workflow runs the check again and pushes to main only if it passes.
- Write the summary, in Markdown, to the file the task names: each key with the pull request it covers and its steps' titles, then the merged features you decided need no tour, with one sentence each on why.
