#!/usr/bin/env bash
set -euo pipefail

REPO="$1"
VERSION="$2"
PR_NUMBER="${3:-}"

mkdir -p /tmp/release-context
echo "$VERSION" > /tmp/release-context/version

PREV_TAG=$(git describe --tags --abbrev=0 HEAD^ 2>/dev/null || echo "")
echo "$PREV_TAG" > /tmp/release-context/prev_tag

if [ -n "$PREV_TAG" ]; then
  git log --oneline --pretty=format:"- %s (%h)" "$PREV_TAG..HEAD" 2>/dev/null | head -50 > /tmp/release-context/git_log
else
  git log --oneline --pretty=format:"- %s (%h)" -50 2>/dev/null > /tmp/release-context/git_log
fi

format_pr_body() {
  ruby -rjson -e '
    data = JSON.parse(STDIN.read)
    items = data.is_a?(Array) ? data : [data]
    items.each do |pr|
      puts "### PR ##{pr["number"]}: #{pr["title"]}"
      body = pr["body"] || "No description provided."
      puts body[0..2000]
      puts ""
      puts "---"
      puts ""
    end
  '
}

if [ -n "$PR_NUMBER" ]; then
  gh pr view "$PR_NUMBER" --repo "$REPO" --json number,title,body 2>/dev/null | format_pr_body > /tmp/release-context/pr_bodies
elif [ -n "$PREV_TAG" ]; then
  gh pr list --repo "$REPO" --state merged --limit 50 --json number,title,body --search "merged:>${PREV_TAG}" 2>/dev/null | format_pr_body > /tmp/release-context/pr_bodies
else
  gh pr list --repo "$REPO" --state merged --limit 20 --json number,title,body 2>/dev/null | format_pr_body > /tmp/release-context/pr_bodies
fi

if [ -n "$PREV_TAG" ]; then
  git diff --stat "$PREV_TAG..HEAD" -- docs-site/ 2>/dev/null > /tmp/release-context/docs_diff_stat
  git diff "$PREV_TAG..HEAD" -- docs-site/docs/ 2>/dev/null | head -200 > /tmp/release-context/docs_diff_content
else
  touch /tmp/release-context/docs_diff_stat /tmp/release-context/docs_diff_content
fi

{
  cat /tmp/release-context/docs_diff_stat
  echo ""
  cat /tmp/release-context/docs_diff_content
} > /tmp/release-context/docs_diff
