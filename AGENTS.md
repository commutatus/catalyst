# AGENTS.md

Setup and test guide for AI coding agents working on Catalyst (formerly cm-admin).

## Repository layout

| Path           | What it is                                                                                                    |
| -------------- | ------------------------------------------------------------------------------------------------------------- |
| `/` (root)     | The `catalyst` Rails engine / gem (`better-platforms-catalyst.gemspec`, Ruby >= 3.3). Code lives in `app/`, `lib/`, `config/`. |
| `feature-app/` | A Rails app that mounts the engine via `gem "better-platforms-catalyst", path: "../"`. **All real specs run here.**            |
| `docs-site/`   | Docusaurus 3 documentation site.                                                                              |
| `mobile-template/` | Templates for the iOS and Android shells (Hotwire Native), packaged with the gem. See [Mobile shells](#mobile-shells). |
| `mobile/`      | **Generated** from `mobile-template/` for `feature-app/`. Don't edit it by hand.                              |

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
docker run -d --name catalyst-pg -p 5432:5432 \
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

No private gem credentials are needed: `BUNDLE_GEMS__BETTERPLATFORMS__DEV` in the workflow is not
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
npm run lint        # ESLint, config in eslint.config.js (`npm run lint:fix` to autofix)
npm run format      # Prettier, config in .prettierrc.json (`npm run format:check` to check only)
npx stylelint <changed .scss files>
```

The gem ships `Catalyst/*` RuboCop cops for the model DSL (`lib/rubocop/cop/catalyst/`), loaded
via the `rubocop-catalyst` lint_roller plugin — `standardrb` and `rubocop` both run them (plugin
entry in `.standard.yml`, `require:` in `.rubocop.yml`). They flag DSL mistakes that crash at boot
(errors) or silently misbehave (warnings): unknown `field_type`/`input_type`/`badge_class` values,
missing required args, wrong block context, removed `cm_*` method names, `actions` ordering, etc.
Shared whitelists live in `lib/catalyst/dsl_constants.rb` and are aliased by the runtime models —
update that file, not the cops, when the DSL surface changes. Cop specs use `expect_offense` under
`feature-app/spec/catalyst/cops/`; suppress only with `# rubocop:disable Catalyst/<Cop>` when a
pattern is intentional.

Consumers can't use the `plugins: [rubocop-catalyst]` shorthand — the gem name
(`better-platforms-catalyst`) doesn't match the plugin name and RuboCop raises
`Plugin::LoadError` looking for a `rubocop-catalyst` gem. In a host app, use either:

```yaml
# .standard.yml
plugins:
  - rubocop-catalyst:
      require_path: rubocop-catalyst
      plugin_class_name: RuboCop::Cop::Catalyst::Plugin

# .rubocop.yml (plain RuboCop)
require: rubocop-catalyst
```

ESLint is a flat-config (`eslint.config.js`, using `defineConfig`/`globalIgnores` from
`eslint/config`) setup: `eslint:recommended` plus `eqeqeq`, `no-var`, `prefer-const`,
`no-nested-ternary`, `no-unneeded-ternary`, `prefer-template`, `dot-notation`,
`prefer-rest-params`, `prefer-arrow-callback`, `object-shorthand`, `radix`,
`no-else-return`, `no-lonely-if`, `operator-assignment`, `logical-assignment-operators`,
`no-console` (warn/error allowed), `default-case`, `no-empty` (empty catch allowed),
unused-disable-directive reporting, `eslint-plugin-import` (import ordering, `catalyst/*` counts as internal),
`eslint-plugin-no-unsanitized` (DOM XSS on `innerHTML`/`insertAdjacentHTML`),
`eslint-plugin-compat` (browser APIs checked against `.browserslistrc` —
important because the engine ships untranspiled ESM via importmap), and a few advisory
`eslint-plugin-unicorn` modern-DOM rules plus `no-alert`/`max-depth` at `warn`. jQuery imports are banned inside
`controllers/` (`no-restricted-imports`); the legacy jQuery modules in `modules/` are the
allowed exception. Runtime globals (`$`, `Turbo`, `Stimulus`, `bootstrap`, `flatpickr`,
`TomSelect`, …) are declared in `catalystGlobals` — add to that object when a new
importmap pin or `window.*` global appears. Prettier is enabled with stock defaults
(`{}`); `eslint-config-prettier` turns off conflicting rules, so never enable formatting
rules in ESLint. Vendored code (`vendor/`, `app/assets/stylesheets/catalyst/dependency/`,
`*.min.*`, build outputs) is excluded via the ignore lists in `eslint.config.js`,
`.prettierignore` and `.stylelintignore`.

Stylelint is not in `package.json`; install it for local runs with
`npm install --no-save stylelint stylelint-config-standard-scss stylelint-config-prettier-scss`.
The `stylelint-config-prettier-scss` shareable config turns off stylelint rules that
conflict with Prettier — Prettier owns `.scss` formatting, stylelint owns semantics.

CI lints every PR (`.github/workflows/linters.yml`): StandardRB runs on the Ruby files changed in the
PR (`.rb`, `.rake`, `.gemspec`, `Gemfile`, `Rakefile`, `config.ru`) and fails the job on offenses;
Prettier `--check` runs on changed `.js/.jsx/.ts/.tsx/.css/.scss/.json` files and fails on
unformatted code; ESLint runs via reviewdog and posts errors *and* warnings as PR
comments, but only on lines the PR added or modified (`filter_mode: added`) — errors
on those lines fail the job; Stylelint posts reviewdog comments on issues in changed
`.scss` files (config in `.stylelintrc.json`) but its job always passes. CI also runs
Brakeman (`.github/workflows/security.yml`). A lefthook pre-commit hook (`lefthook.yml`)
runs `standardrb --fix`, `eslint --fix` and `prettier --write` on staged files. In Claude
Code, `.claude/hooks/format.sh` runs StandardRB or Prettier on each file as it is edited.

## View components

New UI is built with [ViewComponent](https://viewcomponent.org) under `app/components/catalyst/`. Each component
gets its own folder holding `component.rb` and its Slim template, `component.html.slim`, so the class is
`Catalyst::UI::<Name>::Component`:

```
app/components/catalyst/ui/
├── button/
│   ├── component.rb             # Catalyst::UI::Button::Component
│   └── component.html.slim
└── modal/
    ├── component.rb             # Catalyst::UI::Modal::Component
    └── component.html.slim
```

This is a layout ViewComponent supports natively; don't add custom template lookup to support other ones.
Put a component's other files (a Stimulus controller or styles) in its folder too, and share markup by making
it a component rather than a partial. Specs and previews mirror the same paths
(`spec/components/catalyst/ui/button/component_spec.rb`, `spec/components/previews/catalyst/ui/button/component_preview.rb`).

- `Catalyst::ApplicationComponent` is the base class. Use `validate_inclusion!` for enum-like options so a typo
  raises instead of rendering the wrong markup.
- `Catalyst::UI::*` holds Bootstrap-backed primitives (button, modal, alert, badge, info tooltip).
- Components only get data through their constructor: don't read `@model`, `params` or `Current` inside them.
- When moving a helper or partial to a component, keep the old helper method or partial as a thin wrapper that
  renders the component, as host apps may call or override it.
- Each component needs a preview in `feature-app/spec/components/previews/` and a spec in
  `feature-app/spec/components/` (`render_inline`, or `render_preview` to reuse a preview).

Browse previews with [Lookbook](https://lookbook.build) at `/lookbook` when running the feature app in development
(`cd feature-app && bin/rails s`). PR review apps serve it too, at `https://pr-<number>.catalyst.platforms.commutatus.com/lookbook`,
for signed-in reviewers only.

## Onboardings

Every user-facing Catalyst feature gets a folder in `onboardings/<key>/` holding `onboarding.yml`, a short guided tour of
its page. The format and the selectors every list page has are in
`onboardings/README.md`.

- Add or update the folder in the same pull request as the feature (copy an existing one). If you don't, the Bump Gem release
  workflow drafts one with Claude after the version bump (`.github/workflows/onboarding.yml`), for features merged since the last
  stable tag without a tour, and commits it to `main` if it passes the check.
- Engine onboardings get no New badge (a host app's own do) and are hidden in apps without the feature's page.
- `spec/catalyst/onboarding_spec.rb` checks every folder and `spec/catalyst/onboarding_tours_system_spec.rb` walks every
  tour in Chrome. After changing a tour, run
  `.github/scripts/check_onboarding.sh <key>` and look at the step screenshots in `feature-app/artifacts/onboarding_tours/<key>/`.

## Mobile shells

Host apps generate their iOS and Android apps with `rails catalyst:mobile:sync` (`lib/catalyst/mobile_sync.rb`),
from `mobile-template/` and their `config/catalyst_mobile.yml`. This repository's `mobile/` is that output for
`feature-app/` (`feature-app/config/catalyst_mobile.yml`, with `output_dir: ../mobile`).

- Change a shell in `mobile-template/`, never in `mobile/`. Files ending in `.erb` are rendered with the
  settings; everything else is copied as it is.
- Then regenerate and commit both folders: `cd feature-app && RAILS_ENV=test bundle exec rails catalyst:mobile:sync`
  (`RAILS_ENV=test` only because cloud sessions have no development database).
- `spec/catalyst/mobile_sync_spec.rb` fails when `mobile/` doesn't match the templates, so CI catches a missed sync.
- `mobile/ios/Catalyst.xcodeproj` is not committed: `xcodegen generate` creates it from `project.yml`.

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
- **`assets:precompile` runs `npm install` in the engine root** via `Catalyst::CssBundler`
  (`lib/catalyst/css_bundler.rb`), then builds the CSS with Sass into `feature-app/app/assets/builds/`.
  It needs Node and network access; `devDependencies` are skipped outside development (`--omit=dev`)
  so lint tooling never bloats asset builds. After changing engine SCSS, rerun step 6.
- **System specs need Chrome.** Capybara uses headless Chrome through Selenium
  (`feature-app/spec/support/capybara.rb`). If no Chrome is installed, Selenium Manager downloads
  Chrome and chromedriver into `~/.cache/selenium` on the first run (needs network access).
- **No `RAILS_MASTER_KEY` is needed** for the test environment.
- **Setup changes tracked files.** `bundle install` can bump the `catalyst` version in
  `feature-app/Gemfile.lock` and `feature-app/gemfiles/*.lock`. Revert or leave these out of your
  commits unless the change is intended:
  `git checkout -- feature-app/Gemfile.lock feature-app/gemfiles`.
- There is no root `spec/` directory; write specs under `feature-app/spec/`.
- See [AI rules and skills](#ai-rules-and-skills) for coding conventions (commit messages, comments, StandardRB,
  Prettier, DSL usage).
