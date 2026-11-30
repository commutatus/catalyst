#!/bin/bash
# SessionStart hook: gets a Claude Code cloud session ready to run feature-app specs.
#
# Local sessions exit straight away; set up your machine with AGENTS.md instead.

[ "$CLAUDE_CODE_REMOTE" = "true" ] || exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 0

LOG=/tmp/catalyst-session-setup.log
: >"$LOG"
problems=()

MISE="$HOME/.local/bin/mise"
[ -x "$MISE" ] || curl -fsSL https://mise.run | sh >>"$LOG" 2>&1
if [ -x "$MISE" ]; then
  {
    "$MISE" settings set ruby.compile false
    "$MISE" trust -a
    "$MISE" install
  } >>"$LOG" 2>&1
  eval "$("$MISE" env -s bash)"
else
  problems+=("Installing mise failed (see $LOG).")
fi

if [ -n "$CLAUDE_ENV_FILE" ]; then
  {
    [ -x "$MISE" ] && echo "eval \"\$(\"$MISE\" env -s bash)\""
    echo "export RAILS_TEST_VERSION=\${RAILS_TEST_VERSION:-8.1}"
    echo "export BUNDLE_PATH=\"$CLAUDE_PROJECT_DIR/feature-app/vendor/bundle\""
    echo "export SE_SKIP_DRIVER_IN_PATH=true"
  } >>"$CLAUDE_ENV_FILE"
fi
export BUNDLE_PATH="$CLAUDE_PROJECT_DIR/feature-app/vendor/bundle"

if ! pg_isready -h localhost -q 2>/dev/null; then
  service postgresql start >>"$LOG" 2>&1
  for _ in $(seq 1 10); do pg_isready -h localhost -q && break; sleep 1; done
fi
if pg_isready -h localhost -q 2>/dev/null; then
  if ! PGPASSWORD=postgres psql -h localhost -U postgres -tAc "SELECT 1" >/dev/null 2>&1; then
    runuser -u postgres -- psql -qc "ALTER USER postgres PASSWORD 'postgres'" >>"$LOG" 2>&1
  fi
else
  problems+=("PostgreSQL is not running (see $LOG).")
fi

if command -v redis-server >/dev/null; then
  redis-cli ping >/dev/null 2>&1 || redis-server --daemonize yes >>"$LOG" 2>&1
else
  problems+=("redis-server is not installed.")
fi

[ -f feature-app/config/database.yml ] || cp feature-app/config/database.yml.ci feature-app/config/database.yml

wanted_ruby=$(awk '$1 == "ruby" { print $2 }' .tool-versions)
current_ruby=$(ruby -e 'print RUBY_VERSION' 2>/dev/null)
if [ "$current_ruby" != "$wanted_ruby" ]; then
  problems+=("Ruby is ${current_ruby:-missing}, but .tool-versions pins $wanted_ruby (see $LOG).")
elif ! (cd feature-app && { bundle check || bundle install --jobs 4 --retry 3; } >>"$LOG" 2>&1); then
  problems+=("Installing feature-app gems failed (see $LOG).")
else
  (cd feature-app && RAILS_ENV=test bin/rails db:prepare >>"$LOG" 2>&1) ||
    problems+=("Preparing the test database failed (see $LOG).")
  if ! ls feature-app/app/assets/builds/*.css >/dev/null 2>&1; then
    (cd feature-app && RAILS_ENV=test bin/rails assets:precompile >>"$LOG" 2>&1) ||
      problems+=("Building assets failed (see $LOG).")
  fi
fi

if [ ${#problems[@]} -eq 0 ]; then
  echo "catalyst cloud setup: PostgreSQL, Redis and the test database are ready. Run specs from feature-app/ with bundle exec rspec."
else
  echo "catalyst cloud setup finished with problems; specs may not run until they are fixed:"
  printf -- '- %s\n' "${problems[@]}"
fi
exit 0
