---
description: Review unpushed changes, manage PRs, and address review comments
---

# Review and Fix Workflow

This workflow reviews unpushed code changes, creates or updates PRs, and addresses reviewer feedback — all in one flow.

## Prerequisites

Both of the following **must** succeed. If **either** check fails, inform the user of the specific failure and **stop the workflow immediately** — do not proceed to any subsequent steps.

1. **GitHub MCP Server** — Verify the server is configured and connected by making a test MCP call (e.g. `mcp0_get_me`). If it returns an error (e.g. `invalid session`, connection refused), the check has **failed**.
2. **GitHub CLI (`gh`)** — Verify it is installed and authenticated. If the command exits non-zero or reports authentication errors, the check has **failed**.

// turbo

```bash
gh auth status
```

If either check fails, output a clear message like:

> ❌ **Workflow stopped**: GitHub MCP server is not connected / GitHub CLI is not authenticated. Please fix and re-run.

---

## Step 1: Confirm Branch

Clean up any leftover output files from previous runs:

// turbo

```bash
rm -rf .windsurf/workflows/outputs
```

// turbo

```bash
git branch --show-current
```

Ask the user to confirm this is the branch they want to review using `ask_user_question` with options:

- **Yes**: Continue with this branch
- **No**: Let the user specify the correct branch

If the user selects **No**, ask them for the branch name and switch to it:

```bash
git checkout <branch_name>
```

If there are unsaved changes, stash them first:

```bash
git stash
```

---

## Step 2: Review Unpushed Changes

Check if there are any unpushed commits or uncommitted changes:

// turbo

```bash
git status --short
```

// turbo

```bash
git log origin/$(git branch --show-current)..HEAD --oneline
```

If there are unpushed commits or uncommitted changes, invoke the `ai-code-review` skill with caller name `review-and-fix`.

If there are no unpushed changes, skip this step.

---

## Step 3: Check for Open PR

Check if the current branch has an open PR using:

- `mcp0_list_pull_requests` with `head` set to `<owner>:<branch_name>` and `state` set to `open`

If a PR exists and a review output was generated in Step 2, post the AI Code Review Summary table as a comment on the PR using:

- `mcp0_add_issue_comment` with the PR number and the issues table + summary from the review output file

Then proceed to Step 4.

If no PR exists, ask the user using `ask_user_question`:

- **Yes**: Create a new PR
- **No**: Stop the workflow here

If the user selects **Yes**, create the PR using the `create-pull-request` skill:

- Invoke the `create-pull-request` skill for PR title and description guidelines
- Generate the title and description from the branch name, commits, and the review output from Step 2
- **Always** write the PR body to a temp file at `.windsurf/workflows/outputs/pr-body.md` first
- Create the PR using `mcp0_create_pull_request` with the current branch as `head` and the base branch (e.g. `main`) as `base`, reading the body from the temp file

---

## Step 4: Fetch PR Comments

Use the GitHub MCP server to fetch PR comments:

- `mcp0_pull_request_read` with method `get_comments` for general PR comments
- `mcp0_pull_request_read` with method `get_review_comments` for inline code review comments

The `get_review_comments` returns review threads with metadata (`is_resolved`, `is_outdated`, `is_collapsed`) and their associated comments including path, line, author, and body.

Create a list of all unresolved inline review comments with their details.

If there are no comments, post a comment on the PR using `mcp0_add_issue_comment` noting:

- AI Code Review was run (with timestamp)
- No review comments were found to address
- Include the AI Code Review summary from Step 2 if one was generated

Then skip to Step 10 (Cleanup).

---

## Step 5: Review Comments

### Part A: Inline Review Comments (do first)

For each unresolved inline review comment from `get_review_comments`:

1. **Comment Header**: Reviewer name, file, line number
2. **Current Code**: Show the relevant code from the file
3. **Comment**: The reviewer's feedback
4. **My Thoughts**: Analysis of whether the comment is valid and what it means
5. **Proposed Solution**: How to address it

Then ask the user:

> "How would you like to proceed with this comment?"
>
> - **Accept**: Apply the proposed fix
> - **Ignore**: Skip this comment without changes
> - **More Input**: User provides additional context or alternative solution

If user selects **Accept**, apply the fix using edit tools.
If user selects **More Input**, wait for their input and adjust the solution accordingly.

Track which inline comments were resolved vs ignored.

### Part B: General PR Comments (do after inline)

Review general comments from `get_comments` that suggest code changes:

- Skip bot notifications and non-actionable comments
- For suggestions requiring code changes, treat them like inline comments:
  - Identify the relevant file(s) and location(s)
  - Present the suggestion and proposed solution
  - Ask user: Accept / Ignore / More Input

For each accepted general comment, reply to it using:

- `mcp0_add_issue_comment` with a brief note confirming the change was made

Track which general comment suggestions were resolved vs ignored.

---

## Step 6: Commit Changes

After all comments are reviewed, commit the changes:

```bash
git add <modified_files>
```

```bash
git commit -m "<conventional_commit_message>"
```

Follow the commit message rules for formatting and bullet point details.

```bash
git push
```

---

## Step 7: Mark Resolved Comments on GitHub

### Inline Review Comments

Using the thread IDs already retrieved from `get_review_comments` in Step 4, resolve accepted threads.

For each resolved comment (not ignored), resolve the thread:

```bash
gh api graphql -f query='
mutation {
  resolveReviewThread(input: {threadId: "<THREAD_ID>"}) {
    thread { isResolved }
  }
}'
```

Multiple threads can be resolved in a single mutation by using aliases (t1, t2, etc.).

---

## Step 8: Post Summary Comment

Post a summary comment on the PR using `mcp0_add_issue_comment` with a markdown body containing:

- **Inline Review Comments** — table with reviewer, file, comment, and status (✅ Fixed / ⏭️ Deferred)
- **General PR Comments** — table with reviewer, comment, and status
- **Changes** — bullet list of changes made

---

## Step 9: Re-request Reviews

Re-request review from all commenters using the GitHub MCP server:

- `mcp0_update_pull_request` with the PR number and `reviewers` set to the list of commenter usernames

---

## Step 10: Cleanup

Delete any review output files generated during this workflow:

// turbo

```bash
rm -f .windsurf/workflows/outputs/review-and-fix-*.md
```

---

## Summary

Present final status to the user:

| Task                   | Status                  |
| ---------------------- | ----------------------- |
| Commit changes         | ✅ Pushed               |
| Mark comments resolved | ✅ X resolved           |
| Post summary comment   | ✅ Posted               |
| Re-request reviews     | ✅ Reviewers notified   |
| Cleanup                | ✅ Output files deleted |
