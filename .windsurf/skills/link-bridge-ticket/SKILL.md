---
name: link-bridge-ticket
description: Generate a Bridge ticket link from the current git branch name
---

## When to Use

Use this skill whenever a Bridge ticket reference is needed — in PR descriptions, commit messages, or any context where linking to a Bridge task is useful.

## How It Works

1. Get the current git branch name
2. Check if the branch name matches the pattern `^[A-Za-z0-9]+-[0-9]+$` (e.g. `CMAD-324`, `DRE-234`)
3. If it matches, produce a markdown link in this format:

```
Bridge Ticket: [BRANCH_NAME](https://bridge.commutatus.com/cm_admin/tasks/BRANCH_NAME)
```

Replace `BRANCH_NAME` with the actual branch name.

## Examples

- Branch `CMAD-324` → `Bridge Ticket: [CMAD-324](https://bridge.commutatus.com/cm_admin/tasks/CMAD-324)`
- Branch `DRE-42` → `Bridge Ticket: [DRE-42](https://bridge.commutatus.com/cm_admin/tasks/DRE-42)`
- Branch `feature/add-login` → No bridge ticket (does not match pattern)

## Guidelines

- If the branch name does not match the pattern, do not generate a bridge ticket line
- Always use the uppercase branch name exactly as it appears
