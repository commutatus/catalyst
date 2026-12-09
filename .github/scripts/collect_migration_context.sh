#!/usr/bin/env bash
set -euo pipefail

# Adds the code-level context the migration guide needs on top of collect_context.sh,
# which must run first (it writes prev_tag, git_log, pr_bodies and docs_diff).
CONTEXT_DIR=/tmp/release-context
PREV_TAG=$(cat "$CONTEXT_DIR/prev_tag" 2>/dev/null || echo "")

# Engine code only: specs, the feature app, docs and compiled assets don't affect host apps
CODE_PATHS=(app lib config db vendor better-platforms-catalyst.gemspec package.json ':(exclude)app/assets/builds' ':(exclude)*.min.js' ':(exclude)*.map')

if [ -n "$PREV_TAG" ]; then
  git diff --stat=200 "$PREV_TAG..HEAD" -- "${CODE_PATHS[@]}" > "$CONTEXT_DIR/code_diff_stat"
  git diff "$PREV_TAG..HEAD" -- "${CODE_PATHS[@]}" > "$CONTEXT_DIR/code_diff"
else
  : > "$CONTEXT_DIR/code_diff_stat"
  : > "$CONTEXT_DIR/code_diff"
fi

grep '^### ' docs-site/docs/reference/generators.md > "$CONTEXT_DIR/generators" || true

LATEST_GUIDE=$(ls docs-site/docs/upgrading/v*.md 2>/dev/null | sort -V | tail -n 1 || true)
if [ -n "$LATEST_GUIDE" ]; then
  cp "$LATEST_GUIDE" "$CONTEXT_DIR/reference_guide"
else
  : > "$CONTEXT_DIR/reference_guide"
fi
