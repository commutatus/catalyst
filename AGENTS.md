# AGENTS.md

Setup and test guide for AI coding agents working on cm-admin.

## Repository layout

| Path           | What it is                                                                                                    |
| -------------- | ------------------------------------------------------------------------------------------------------------- |
| `/` (root)     | The `cm-admin` Rails engine / gem (`cm_admin.gemspec`, Ruby >= 3.3). Code lives in `app/`, `lib/`, `config/`. |
| `feature-app/` | A Rails app that mounts the engine via `gem "cm-admin", path: "../"`. **All real specs run here.**            |
| `docs-site/`   | Docusaurus 3 documentation site.                                                                              |

`feature-app/` runs its specs under an [Appraisal](https://github.com/thoughtbot/appraisal) matrix
(`feature-app/Appraisals`): `rails-8.0` and `rails-8.1`. CI runs both.

## Toolchain

Ruby and Node versions come from `.tool-versions` — root and `feature-app/` files agree, and
CI reads the same files. Just run `mise install` from the repo root; don't hardcode versions here.

| Tool       | Version    | Notes                                                                      |
| ---------- | ---------- | -------------------------------------------------------------------------- |
| PostgreSQL | 17         | User `postgres` / password `postgres` on `localhost:5432`.                 |
| Chrome     | any recent | Headless Chrome for system specs (`feature-app/spec/support/capybara.rb`). |

## Fresh environment setup (Ubuntu / Debian)

Run everything from the repo root unless a step `cd`s. Steps 1–2 are one-time machine setup;
steps 3–6 match the CI job.

### 1. Ruby and Node

```bash
curl -fsSL https://mise.run | sh
~/.local/bin/mise trust -a
~/.local/bin/mise install                  # installs ruby + node versions pinned in .tool-versions
eval "$(~/.local/bin/mise env -s bash)"    # load the toolchain into this shell
ruby -v && node -v
```

Building gems with native extensions (`pg`, etc.) needs:

```bash
sudo apt-get update && sudo apt-get install -y build-essential libpq-dev libyaml-dev libssl-dev zlib1g-dev libffi-dev
```

### 2. PostgreSQL 17

Either a container (same as the CI service):

```bash
docker run -d --name cm-admin-pg -p 5432:5432 \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres postgres:17
```

or a native install (use this if Docker Hub rate-limits you):

```bash
sudo apt-get install -y postgresql-common
sudo /usr/share/postgresql-common/pgdg/apt.postgresql.org.sh -y
sudo apt-get install -y postgresql-17
sudo service postgresql start
sudo -u postgres psql -c "ALTER USER postgres PASSWORD 'postgres';"
```

### 3. Ruby gems

`RAILS_TEST_VERSION` picks the appraisal (`8.0` or `8.1`); CI uses it for every step below.

```bash
export RAILS_TEST_VERSION=8.1
export BUNDLE_PATH="$PWD/feature-app/vendor/bundle" BUNDLE_JOBS=4 BUNDLE_RETRY=3

cd feature-app
bundle install
bundle exec appraisal generate                # don't use `appraisal install`: it installs every appraisal
BUNDLE_GEMFILE="$PWD/gemfiles/rails_${RAILS_TEST_VERSION}.gemfile" bundle install
cd ..
```

No private gem credentials are needed: `BUNDLE_CM___GEMS__COMMUTATUS__COM` in the workflow is not
used by any Gemfile.

### 4. JS dependencies (repo root)

```bash
npm ci --prefer-offline --no-audit --no-fund
```

### 5. Test database

```bash
cd feature-app
cp config/database.yml.ci config/database.yml
RAILS_ENV=test bundle exec rails db:drop db:create db:migrate
RAILS_ENV=test bundle exec rake parallel:drop parallel:create parallel:load_schema parallel:seed
```

### 6. Assets

```bash
RAILS_ENV=test bundle exec rails assets:precompile
```

## Claude Code cloud sessions

No setup script is needed: the `SessionStart` hook in `.claude/hooks/cloud-setup.sh` installs Ruby
and Node from `.tool-versions` (via mise) and the gems, starts PostgreSQL and Redis, creates
`config/database.yml`, prepares the test database, builds assets if missing and exports
`RAILS_TEST_VERSION`, `BUNDLE_PATH` and the toolchain for later commands.

## AI rules and skills

Coding conventions come from [ai-workflow-config](https://github.com/commutatus/ai-workflow-config), synced
by [cm-tools](https://github.com/commutatus/cm-tools). The team uses both Devin and Claude Code, so the
project keeps one copy per tool:

| Tool        | Rules           | Docs           |
| ----------- | --------------- | -------------- |
| Devin       | `.devin/rules`  | `.devin/docs`  |
| Claude Code | `.claude/rules` | `.claude/docs` |

Both are generated: don't edit them by hand. Change the rule in ai-workflow-config, then sync **both**
providers so the two copies stay identical, and commit the result:

```bash
cm-tools ai-config-sync --platform rails --provider devin
cm-tools ai-config-sync --platform rails --provider claude
```

Add `--verify` to check whether a sync is needed. Claude Code loads `.claude/rules/commit-message.md` in every
session and the other rules when it reads a matching file (their `paths` front matter).

Skills (`/do-task`, `/review-and-fix`, …) are linked into each developer's home directory by the same commands
(`~/.config/devin/skills`, `~/.claude/skills`), so Claude Code cloud sessions don't have them.

## Running tests

From `feature-app/`, with `RAILS_TEST_VERSION` and `BUNDLE_PATH` still exported:

```bash
# Full suite, exactly like CI (parallel, one process per CPU core)
bundle exec appraisal rails-${RAILS_TEST_VERSION} parallel_rspec spec

# A single file or example, while iterating (uses feature-app/Gemfile.lock)
bundle exec rspec spec/models/blog_management_spec.rb
bundle exec rspec spec/cm_admin/display_if_spec.rb:42
```

- `SCREENSHOTS=1` captures a screenshot for every system example. Failing examples always get one.
  They are written to `feature-app/artifacts/screenshots/`.
- To test the other Rails version, set `RAILS_TEST_VERSION=8.0` and repeat steps 3, 5 and 6.

## Contribution workflow

1. Make the change; add or update specs under `feature-app/spec/`.
2. Run the affected specs from `feature-app/` (see [Running tests](#running-tests)).
3. Lint changed files (see [Lint](#lint)).
4. Commit (Conventional Commits, see `commit-message.md` in [AI rules](#ai-rules-and-skills)) and push the branch.
5. Watch the PR checks: the `linters` workflow lints the changed files and the `Tests` workflow runs
   the suite; fix any failures and push again.

## Lint

```bash
(cd feature-app && bundle exec standardrb <changed .rb files>) # config in root .standard.yml
npx prettier --write <changed .js/.css/.scss/.json files>
npx stylelint <changed .scss files>
```

Stylelint is not in `package.json`; install it for local runs with
`npm install --no-save stylelint stylelint-config-standard-scss`.

The gem also ships custom `CmAdmin` RuboCop cops (`lib/rubocop/cop/cm_admin/`) that lint the model DSL —
`field_type:`/`input_type:`/`filter`/`badge_class` whitelists, `step`/`form` block placement, action
options and deprecated methods (`cm_show_section` → `cm_section`). They only fire inside
`cm_admin do ... end` blocks, so host-app methods named `filter` or `sort` are ignored.
`.standard.yml` loads them as a lint_roller plugin and `.rubocop.yml` requires them, so
`bundle exec standardrb`, `bundle exec rubocop` and Ruby LSP diagnostics already include them; to run
just these cops: `bundle exec rubocop --require rubocop-cm_admin --force-default-config --only CmAdmin <files>`.

Host apps must NOT write `plugins: [cm-admin]` — RuboCop resolves a bare plugin
name to `require "cm-admin"`, which loads the whole Rails engine and crashes
outside a booted app. The working entry (already in `.standard.yml`) is:

```yaml
plugins:
  - rubocop-cm_admin:
      require_path: rubocop-cm_admin
      plugin_class_name: "RuboCop::Cop::CmAdmin::Plugin"
```

or the older `require: rubocop-cm_admin` directive. When DSL validation
changes (new `field_type`/`input_type`/filter options, new required keywords,
new block-placement rules), update `CmAdmin::DslConstants` and the matching
cop in the same commit — the cops are only trustworthy while they mirror the
runtime.

If a `CmAdmin` offense is a false positive, suppress it the standard RuboCop way — don't work around
the cop by restructuring valid DSL code: add `# rubocop:disable CmAdmin/<CopName>` on the offending
line, wrap a section in `# rubocop:disable/enable CmAdmin/<CopName>`, or `# rubocop:disable CmAdmin`
for the whole cop set. For a cop that is systematically wrong, a host app can opt out per-cop
(`CmAdmin/<CopName>: { Enabled: false }`) or per-file (`Exclude:`) in its own `.rubocop.yml` — then
report it so the cop can be fixed upstream.

CI lints every PR (`.github/workflows/linters.yml`): StandardRB runs on the Ruby files changed in the
PR (`.rb`, `.rake`, `.gemspec`, `Gemfile`, `Rakefile`, `config.ru`) and fails the job on offenses;
the `CmAdmin` DSL cops run over every `*/models/concerns/cm_admin/` directory and fail on offenses;
Stylelint posts reviewdog comments on issues in changed `.scss` files (config in `.stylelintrc.json`)
but its job always passes. CI also runs Brakeman (`.github/workflows/security.yml`). A lefthook
pre-commit hook (`lefthook.yml`) runs `standardrb --fix` on staged Ruby files. In Claude Code,
`.claude/hooks/format.sh` runs StandardRB or Prettier on each file as it is edited.

## View components

New UI is built with [ViewComponent](https://viewcomponent.org) under `app/components/cm_admin/`. Each component
gets its own folder holding `component.rb` and its Slim template, `component.html.slim`, so the class is
`CmAdmin::UI::<Name>::Component`:

```
app/components/cm_admin/ui/
├── button/
│   ├── component.rb             # CmAdmin::UI::Button::Component
│   └── component.html.slim
└── modal/
    ├── component.rb             # CmAdmin::UI::Modal::Component
    └── component.html.slim
```

This is a layout ViewComponent supports natively; don't add custom template lookup to support other ones.
Put a component's other files (a Stimulus controller or styles) in its folder too, and share markup by making
it a component rather than a partial. Specs and previews mirror the same paths
(`spec/components/cm_admin/ui/button/component_spec.rb`, `spec/components/previews/cm_admin/ui/button/component_preview.rb`).

- `CmAdmin::ApplicationComponent` is the base class. Use `validate_inclusion!` for enum-like options so a typo
  raises instead of rendering the wrong markup.
- `CmAdmin::UI::*` holds Bootstrap-backed primitives (button, modal, alert, badge, info tooltip).
- Components only get data through their constructor: don't read `@model`, `params` or `Current` inside them.
- When moving a helper or partial to a component, keep the old helper method or partial as a thin wrapper that
  renders the component, as host apps may call or override it.
- Each component needs a preview in `feature-app/spec/components/previews/` and a spec in
  `feature-app/spec/components/` (`render_inline`, or `render_preview` to reuse a preview).

Browse previews with [Lookbook](https://lookbook.build) at `/lookbook` when running the feature app in development
(`cd feature-app && bin/rails s`). PR review apps serve it too, at `https://pr-<number>.catalyst.platforms.commutatus.com/lookbook`,
for signed-in reviewers only.

## Docs site

```bash
cd docs-site
npm ci
npm run build    # or `npm start` for a dev server
```

`docs-site/docs/` is organised by product area (`getting-started/`, `views/`, `fields/`,
`filters-search/`, `actions/`, `access-control/`, `features/`, `customization/`, `graphql/`,
`reference/`, `upgrading/`), plus `release-notes/` (generated) and `contributing/` (gem
maintainers; its own navbar sidebar). Conventions:

- Kebab-case file names; ordering comes from `sidebar_position` front matter and each folder's
  `_category_.json`, never numbered folder names. Pages get `title` and `description` front matter.
- Page template: purpose sentence, quick example, options table, recipes, related links.
- Moving a page? Add a mapping in `docs-site/redirects.ts` so old URLs keep working, and update
  `sidebar_position` where needed.
- Release tooling writes into `release-notes/` and `upgrading/` — don't rename those folders
  without updating `.github/scripts` and `.github/lib`.

## Gotchas

- **`config/database.yml` is machine-specific and gitignored.** Always create it from
  `config/database.yml.ci`; never commit it.
- **Parallel test databases** are named `feature_test_app_test<TEST_ENV_NUMBER>`
  (`feature_test_app_test`, `feature_test_app_test2`, …). After a schema change, rerun step 5.
- **`assets:precompile` runs `npm install` in the engine root** via `CmAdminCssBundler`
  (`lib/cm_admin_css_bundler.rb`), then builds the CSS with Sass into `feature-app/app/assets/builds/`.
  It needs Node and network access. After changing engine SCSS, rerun step 6.
- **System specs need Chrome.** Capybara uses headless Chrome through Selenium
  (`feature-app/spec/support/capybara.rb`). If no Chrome is installed, Selenium Manager downloads
  Chrome and chromedriver into `~/.cache/selenium` on the first run (needs network access).
- **No `RAILS_MASTER_KEY` is needed** for the test environment.
- **Setup changes tracked files.** `bundle install` can bump the `cm-admin` version in
  `feature-app/Gemfile.lock` and `feature-app/gemfiles/*.lock`. Revert or leave these out of your
  commits unless the change is intended:
  `git checkout -- feature-app/Gemfile.lock feature-app/gemfiles`.
- There is no root `spec/` directory; write specs under `feature-app/spec/`.
- See [AI rules and skills](#ai-rules-and-skills) for coding conventions (commit messages, comments, StandardRB,
  Prettier, DSL usage).
