#!/usr/bin/env bash
set -euo pipefail

REPO="$1"
VERSION="$2"

mkdir -p /tmp/release-context
echo "$VERSION" > /tmp/release-context/version

PREV_TAG=$(git describe --tags --abbrev=0 HEAD^ 2>/dev/null || echo "")
echo "$PREV_TAG" > /tmp/release-context/prev_tag

if [ -n "$PREV_TAG" ]; then
  git log --oneline --pretty=format:"- %s (%h)%n" "$PREV_TAG..HEAD" 2>/dev/null | head -50 > /tmp/release-context/git_log
else
  git log --oneline --pretty=format:"- %s (%h)%n" -50 2>/dev/null > /tmp/release-context/git_log
fi

format_pr_body() {
  ruby -rjson -e '
    def extract_media_urls(body)
      urls = body.scan(/!\[[^\]]*\]\((https?:\/\/[^)\s]+)\)/).flatten
      urls += body.scan(/<(?:img|video|source)[^>]+src=["\x27]([^"\x27]+)["\x27]/i).flatten
      urls += body.scan(%r{https?://github\.com/user-attachments/assets/[A-Za-z0-9-]+})
      urls += body.scan(%r{https?://\S+?\.(?:mp4|mov|webm|m4v)(?:[?#]\S*)?}i)
      urls.uniq
    end

    data = JSON.parse(STDIN.read)
    items = data.is_a?(Array) ? data : [data]
    items.each do |pr|
      puts "### PR ##{pr["number"]}: #{pr["title"]}"
      puts "URL: #{pr["url"]}"
      body = pr["body"] || "No description provided."
      puts body[0..2000]
      media_urls = extract_media_urls(body)
      puts "Media attachments: #{media_urls.join(", ")}" if media_urls.any?
      puts ""
      puts "---"
      puts ""
    end
  '
}

if [ -n "$PREV_TAG" ]; then
  TAG_DATE=$(git log -1 --format=%cd --date=short "$PREV_TAG" 2>/dev/null || true)
  if [ -n "$TAG_DATE" ]; then
    gh pr list --repo "$REPO" --state merged --limit 50 --json number,title,body,url --search "merged:>=$TAG_DATE" 2>/dev/null | format_pr_body > /tmp/release-context/pr_bodies
  else
    gh pr list --repo "$REPO" --state merged --limit 50 --json number,title,body,url 2>/dev/null | format_pr_body > /tmp/release-context/pr_bodies
  fi
else
  gh pr list --repo "$REPO" --state merged --limit 20 --json number,title,body,url 2>/dev/null | format_pr_body > /tmp/release-context/pr_bodies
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
