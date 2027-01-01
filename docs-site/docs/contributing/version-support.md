---
title: Ruby & Rails Versions
sidebar_label: 💎 Ruby & Rails Versions
description: Who keeps Catalyst's Ruby and Rails versions current, when versions are added or dropped, and how appraisal locks are maintained.
sidebar_position: 6
---

# Ruby & Rails Versions

`better-platforms-catalyst.gemspec` is the source of truth for the supported minimums. Catalyst currently requires **Ruby 4.0 or later** and **Rails 8.1 or later**.

## CI coverage

| Rails                         | Ruby     | Asset pipeline       |
| ----------------------------- | -------- | -------------------- |
| Latest Rails 8.1 patch        | 4.0, 4.1 | Sprockets            |
| Latest Rails 8.1 patch        | 4.0      | Propshaft            |
| Rails `main` (the future 8.2) | 4.0      | Sprockets            |

Rails 8.1 uses `~> 8.1.0` in `feature-app/Appraisals`, so a lock refresh picks up new patch releases without a manual constraint change. Rails 8.2 is not released yet, so its appraisal tracks the `rails/rails` `main` branch.

## Owner

The Catalyst lead maintainer (currently [@mikevic](https://github.com/mikevic)) is the accountable owner of version support. They may delegate the monthly checklist below to another maintainer in `.github/CODEOWNERS`, but they remain responsible for making sure the review happens and for getting a CODEOWNERS decision before a supported version is dropped.

## Monthly review

Do this review in the first week of each month:

1. Check the current [Ruby releases](https://www.ruby-lang.org/en/downloads/releases/), [Rails releases](https://rubygems.org/gems/rails/versions), and support dates on endoflife.date for [Ruby](https://endoflife.date/ruby) and [Rails](https://endoflife.date/rails).
2. Review the open Dependabot PRs. Dependabot covers `/` and `/feature-app` for gems, `/` and `/docs-site` for npm packages, and GitHub Actions.
3. Refresh the appraisal locks and open one PR with the result:

   ```bash
   cd feature-app
   BUNDLE_GEMFILE="$PWD/gemfiles/rails_8.1.gemfile" bundle update
   BUNDLE_GEMFILE="$PWD/gemfiles/rails_8.2.gemfile" bundle update
   ```

   If `feature-app/Appraisals` changed first, run `bundle exec appraisal generate` before those commands.

4. Let CI prove the PR. Investigate failures caused by the updated Rails `main` commit separately from ordinary dependency regressions: the first can mean Catalyst needs a Rails-compatibility fix, while the second usually needs a constrained dependency or an upstream report.
5. Review the host-app fleet: scan the default branches of the organisation's repositories for `better-platforms-catalyst`, `cm-admin` and `cm_admin`, and record each app's Ruby version, locked Rails version and locked Catalyst/cm-admin version. Use that list when planning adoption work and whenever a version floor increase is proposed.

Dependabot cannot manage `feature-app/gemfiles` as configured today. Its Bundler fetcher looks for `Gemfile`, `gems.rb` or a gemspec and does not recognise Appraisal's custom `rails_*.gemfile` names. Do not add that directory to `.github/dependabot.yml` as a no-op; the monthly lock refresh above is the owner-driven process until the appraisal layout changes to files Dependabot supports.

## Adding a Ruby version

1. Wait for the final release, not a preview or release candidate, and for a `ruby/setup-ruby` release that supports it.
2. Add the new series to the CI matrix on the current stable Rails version. Keep the rest of the matrix on the existing Ruby series until the new one is green, so the CI cost stays small and failures are easy to attribute.
3. Fix or report every dependency that does not compile or run on the new Ruby. A test-only dependency still blocks adoption because contributors and CI cannot install the bundle.
4. After the matrix is green, decide separately whether the new series becomes the contributor default in `.tool-versions` and `feature-app/.ruby-version`.

## Adding a Rails version

1. Track the next minor on `rails/rails` `main` while it is unreleased, and refresh its locked commit in the monthly review.
2. When the first stable release of that minor ships, change the appraisal to `~> x.y.0` so patch releases float, and move the previous stable minor to the list of versions due for removal under the support policy.
3. Keep the exact patch out of `Appraisals`; the lockfile records the patch CI last verified.

## Dropping a Ruby or Rails version

Catalyst's default support window is the latest two stable Ruby minor series and the latest two stable Rails minor series, plus the next unreleased Rails minor for early compatibility work. A version may also be dropped during its final three months of security support. Any drop is a maintainer decision, not an automated one.

When a minimum is raised:

1. Get an explicit decision from the CODEOWNERS.
2. Remove the version from CI, `feature-app/Appraisals` and `feature-app/gemfiles`, and raise the gemspec minimum in the same change.
3. List the known host apps that cannot take the new Catalyst version because of either new minimum.
4. State both exact minimums in the release's upgrade guide, even when only one of them changed.
5. Update the installation, local setup and gem release docs in the same PR.

A version floor increase is invisible to apps already on the new minimum, but it is a breaking package-manager constraint for apps below it. Never merge it as a routine dependency update.
