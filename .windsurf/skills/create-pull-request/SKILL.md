---
name: create-pull-request
description: Create a pull request with a well-structured title and description following the company PR template
---

## PR Title

Generate the title using conventional commit format:

`type(scope): concise description`

- Derive the type from the nature of changes (feat, fix, refactor, docs, chore, etc.)
- Derive the scope from the primary area of code affected
- Keep it concise and descriptive

## PR Description Template

Use the following company PR template. Remove any sections that are not relevant.

```markdown
- **Bridge Ticket:** If the branch name matches the pattern `^[A-Za-z0-9]+-[0-9]+$` (e.g. `DRE-234`), prepend the following line to the top of the PR description:

Bridge Ticket: https://bridge.commutatus.com/cm_admin/tasks/{{branch_name}}

Replace `{{branch_name}}` with the actual current branch name.

## What does this change do?

<!-- Summarize the net change in clear prose -->

## Why is this change needed?

<!-- Explain the engineering goal and business objective -->

## How were the changes done?

<!-- Highlight significant design decisions -->

## How was testing done?

<!-- Describe test approach and results -->

## Screenshots/Recording (optional)

<!-- Before/after screenshots or flow recordings -->

## AI Code Review Summary

<!-- Auto-generated from pre-push code review -->

## Anything Else?

<!-- Architecture changes, technical debt, challenges, optimizations -->
```

## How to Populate the Description

1. **What does this change do?** — Summarize from the commit messages and diff
2. **Why is this change needed?** — Infer from branch name, commits, and any review output. If unclear, ask the user
3. **How were the changes done?** — Highlight key design decisions from the diff (e.g. new patterns, libraries, architectural choices)
4. **How was testing done?** — Check for test files in the diff. If none, note that and ask the user
5. **Screenshots/Recording** — Skip unless the user provides them
6. **AI Code Review Summary** — If a review output file exists at `.windsurf/workflows/outputs/review-and-fix-<DATE>.md`, include the issues table and summary from it. If no review was done, remove this section
7. **Anything Else?** — Note any technical debt, trade-offs, or follow-up work identified during review

## Guidelines

- Remove empty sections from the final PR description
- Keep descriptions factual — don't speculate about intent if unclear, ask the user
- Reference issue/ticket numbers if available (e.g. from branch name like `feature/TICKET-123-description`)
- Use bullet points for lists of changes rather than long paragraphs
