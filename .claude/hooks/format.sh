#!/bin/bash
# PostToolUse hook: formats the file Claude just edited, with StandardRB for Ruby and
# Prettier for JS, CSS, SCSS and JSON. Offences it can't fix are shown to Claude.

file=$(jq -r '.tool_input.file_path // empty')
[ -f "$file" ] || exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 0

case "$file" in
  "$CLAUDE_PROJECT_DIR"/*) ;;
  *) exit 0 ;;
esac
case "$file" in
  */vendor/* | */node_modules/* | */app/assets/builds/* | *-lock.json) exit 0 ;;
esac

[ -x "$HOME/.local/bin/mise" ] && eval "$("$HOME/.local/bin/mise" env -s bash)"
[ -z "$BUNDLE_PATH" ] && [ -d feature-app/vendor/bundle ] && export BUNDLE_PATH="$PWD/feature-app/vendor/bundle"

case "$file" in
  *.rb | *.rake | *.gemspec | */Gemfile | */Rakefile | */config.ru)
    output=$(cd feature-app && bundle exec standardrb --fix "$file" 2>&1) ;;
  *.js | *.jsx | *.ts | *.tsx | *.css | *.scss | *.json)
    output=$(npx --yes prettier --write --log-level warn "$file" 2>&1) ;;
  *) exit 0 ;;
esac || {
  echo "$output" >&2
  exit 2
}
exit 0
