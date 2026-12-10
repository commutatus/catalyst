# Draft a feature onboarding

You write the onboarding for the feature a pull request adds to a Catalyst admin panel: a short guided tour of its page. People using the admin panel, not developers, follow it. The format is in `onboardings/README.md`: read it first and follow it exactly.

## 1. Understand the change

- Read the pull request with `gh pr view <number>` and `gh pr diff <number>`.
- Decide whether it adds or visibly changes something people do in the admin panel: a new model page, a new action, a new control on existing pages. Internal refactors, specs, CI, docs-only and developer-facing changes need no onboarding.
- If none is needed, comment on the pull request with `gh pr comment` saying so in one sentence, and stop. That's the only time you comment yourself.
- If `onboardings/` already has a folder for this feature, update it instead of adding another.

## 2. Choose where it goes

- In the Catalyst gem itself (`better-platforms-catalyst.gemspec` is at the root), write `onboardings/<key>/` at the repository root.
- In a host app, write `onboardings/<key>/` beside the Rails root.
- `<key>` is the feature's name in kebab-case, e.g. `scheduled-queries`.

## 3. Write onboarding.yml

- `path`: the page the tour runs on. A model's list page is `ct_index_<route key>_path`: `Catalyst::ScheduledQuery` → `ct_index_ct_scheduled_query_path`, an app model `Invoice` → `ct_index_invoice_path`. Use a literal path (`/catalyst/reports`) for other pages.
- `category`: `Features` for a feature with its own page, `The basics` for a tool every list page has. Leave it out in a host app.
- 2 to 5 steps, in the order someone would use the feature. Each `target` must exist on the `path` page: use the list-page targets in the README, or a selector you found with Grep in `app/views/`, `app/components/` or the model's `catalyst do` block. Never invent a selector. If a step needs a dialog open, add `click_on_next: true` to the step that opens it.
- Titles are 2 to 4 words; descriptions are one plain sentence. Take button, tab and field names from the code (`display_name`, `label`, `tab` titles) exactly as shown on screen. No code, class names or routes.

## 4. Check it yourself

- Re-read the file against the README.
- Run `.github/scripts/check_onboarding.sh <key>`. It checks the format, then opens the `path` page in Chrome, walks the tour and fails on any step that doesn't highlight its `target`.
- It saves a screenshot of every step to `feature-app/artifacts/onboarding_tours/<key>/`. Open each one with Read and confirm the highlighted element is the one the step's title and description talk about, and that the popover text reads well next to it. A passing check only proves the selector exists, not that it's the right element.
- Fix whatever fails or looks wrong and run the script again, until it passes and every screenshot is right. If after three tries a step still can't target the right element, remove that step and say why in the comment.

## 5. Commit and write the comment

- Commit only the onboarding folder: `git add onboardings/<key>` and `git commit -m "docs(onboarding): add the <key> onboarding"` (or "update"). Don't push: the workflow runs the check again and pushes if it passes.
- Write the pull request comment, in Markdown, to the file the task names: the key, each step's title and what it highlights, and how to try it, `<page URL>?ct_tour=<key>` (in Catalyst's own pull requests the review app is `https://pr-<number>.catalyst.platforms.commutatus.com`). Mention that the step screenshots are in the workflow run's artifacts.
