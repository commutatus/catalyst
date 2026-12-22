#!/usr/bin/env bash
# Usage: check_release_protection.sh <branch>
set -euo pipefail

BRANCH="$1"
failed=0

environment=$(gh api "repos/$GITHUB_REPOSITORY/environments/release")
if ! jq -e 'any(.protection_rules[]; .type == "required_reviewers" and .prevent_self_review and (.reviewers | length > 0))' <<< "$environment" > /dev/null; then
  echo "::error::The release environment must require approval from someone other than the person who started the release"
  failed=1
fi

rules=$(gh api "repos/$GITHUB_REPOSITORY/rules/branches/$BRANCH")
if ! jq -e 'any(.[]; .type == "pull_request" and .parameters.required_approving_review_count > 0)' <<< "$rules" > /dev/null; then
  echo "::error::The $BRANCH branch must require an approved pull request"
  failed=1
fi

exit "$failed"
