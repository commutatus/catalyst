#!/usr/bin/env bash
set -euo pipefail

REPO="$1"
VERSION="$2"

mkdir -p /tmp/release-context
echo "$VERSION" > /tmp/release-context/version

# Exclude prerelease tags (beta/rc) so the range starts at the last stable release
PREV_TAG=$(git describe --tags --abbrev=0 --exclude='*beta*' --exclude='*rc*' HEAD^ 2>/dev/null || echo "")
echo "$PREV_TAG" > /tmp/release-context/prev_tag

if [ -n "$PREV_TAG" ]; then
  git log --oneline --pretty=format:"- %s (%h)%n" -50 "$PREV_TAG..HEAD" 2>/dev/null > /tmp/release-context/git_log
else
  git log --oneline --pretty=format:"- %s (%h)%n" -50 2>/dev/null > /tmp/release-context/git_log
fi

format_pr_body() {
  ruby -rjson -e '
    range_commits = File.exist?(ARGV[0]) ? File.read(ARGV[0]).split : []
    range_prs = File.exist?(ARGV[1]) ? File.read(ARGV[1]).split.map(&:to_i) : []
    filter = range_commits.any? || range_prs.any?
    data = JSON.parse(STDIN.read)
    items = data.is_a?(Array) ? data : [data]
    items.each do |pr|
      next if filter &&
              !range_prs.include?(pr["number"]) &&
              !range_commits.include?(pr.dig("mergeCommit", "oid"))
      puts pr["isCrossRepository"] ? "### PR ##{pr["number"]}" : "### PR ##{pr["number"]}: #{pr["title"]}"
      puts "URL: #{pr["url"]}"
      author = pr.dig("author", "login") || "unknown"
      puts "Author: @#{author}"
      # Fork authors can edit this text after the merge review, and the output is pushed to main
      body = if pr["isCrossRepository"]
        "PR from a fork: title and description left out. See the git log and diffs."
      else
        pr["body"] || "No description provided."
      end
      puts body[0..2000]
      puts ""
      puts "---"
      puts ""
    end
  ' "$1" "$2"
}

if [ -n "$PREV_TAG" ]; then
  # The gh search below is only day-granular (merged:>=YYYY-MM-DD), so when
  # several releases ship on the same day it returns PRs already covered by
  # earlier releases. Restrict context to PRs merged inside PREV_TAG..HEAD
  # (matching either the merge commit oid or the #NNNN ref in the subjects).
  git rev-list "$PREV_TAG..HEAD" 2>/dev/null > /tmp/release-context/range_commits || true
  (git log --pretty=format:%s "$PREV_TAG..HEAD" 2>/dev/null | grep -oE '#[0-9]+' | tr -d '#' | sort -u \
    > /tmp/release-context/range_pr_numbers) || true
  TAG_DATE=$(git log -1 --format=%cd --date=short "$PREV_TAG" 2>/dev/null || true)
  if [ -n "$TAG_DATE" ]; then
    gh pr list --repo "$REPO" --state merged --limit 50 --json number,title,body,url,mergeCommit,author,isCrossRepository --search "merged:>=$TAG_DATE" 2>/dev/null \
      | format_pr_body /tmp/release-context/range_commits /tmp/release-context/range_pr_numbers > /tmp/release-context/pr_bodies
  else
    gh pr list --repo "$REPO" --state merged --limit 50 --json number,title,body,url,mergeCommit,author,isCrossRepository 2>/dev/null \
      | format_pr_body /tmp/release-context/range_commits /tmp/release-context/range_pr_numbers > /tmp/release-context/pr_bodies
  fi
else
  gh pr list --repo "$REPO" --state merged --limit 20 --json number,title,body,url,mergeCommit,author,isCrossRepository 2>/dev/null \
    | format_pr_body /dev/null /dev/null > /tmp/release-context/pr_bodies
fi

if [ -n "$PREV_TAG" ]; then
  git diff --stat "$PREV_TAG..HEAD" -- docs-site/ 2>/dev/null > /tmp/release-context/docs_diff_stat
  git diff "$PREV_TAG..HEAD" -- docs-site/docs/ 2>/dev/null > /tmp/release-context/docs_diff_content
else
  touch /tmp/release-context/docs_diff_stat /tmp/release-context/docs_diff_content
fi

{
  cat /tmp/release-context/docs_diff_stat
  echo ""
  cat /tmp/release-context/docs_diff_content
} > /tmp/release-context/docs_diff
