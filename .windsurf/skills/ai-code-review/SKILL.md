---
name: ai-code-review
description: Review code changes for bugs and issues, present findings interactively, and save a review output summary
---

## Step 1: Get the Diff

Get the diff of changes to review. The caller should provide the diff, but if not available:

// turbo

```bash
git diff origin/$(git branch --show-current)..HEAD
```

For uncommitted changes:

// turbo

```bash
git diff
```

## Step 2: Review Changes

Follow the code review rubric from:

`/.windsurf/skills/ai-code-review/code-review-guidelines.md`

For each changed file, read the file and analyze the changes based on the skill's focus areas and guidelines.

## Step 3: Present Summary

Provide the user a short summary of all issues found, grouped by severity.

## Step 4: Iterate Through Issues

For each issue found:

1. **Issue**: File, line number, severity, and description
2. Ask the user using `ask_user_question`:
   - **Address**: Fix the issue together
   - **Skip**: Skip this issue (user must provide a reason)

If user selects **Address**:

1. Write the code fix
2. Ask the user to **Accept** or **Reject** the suggestion
3. If rejected, let the user work on it themselves

Track each issue's resolution status and any skip reasons.

## Step 5: Save Review Output

Save a summary file at `.windsurf/workflows/outputs/<caller>-<DATE>.md` where `<caller>` is provided by the invoking workflow (e.g. `review`, `review-and-fix`).

Use a human-readable timestamp format with timezone, e.g. `Apr 12, 2026 at 6:58pm EDT`.

```markdown
# Code Review Summary - <DATE>

**Branch**: <branch_name>
**Reviewed**: <timestamp>

## Issues

| #   | Severity    | File         | Description | Status     | Notes           |
| --- | ----------- | ------------ | ----------- | ---------- | --------------- |
| 1   | 🔴 Critical | `file.rb:10` | Description | ✅ Fixed   |                 |
| 2   | 🟠 Major    | `file.rb:25` | Description | ⏭️ Skipped | Reason provided |

## Summary

- **Total Issues**: X
- **Fixed**: Y
- **Skipped**: Z
```

If no issues were found, still save the output file with:

```markdown
# Code Review Summary - <DATE>

**Branch**: <branch_name>
**Reviewed**: <timestamp>

No issues found. ✅
```
