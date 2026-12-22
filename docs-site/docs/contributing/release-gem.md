---
title: "Releasing the Gem"
sidebar_label: 💎 Releasing the Gem
description: "How Catalyst is published to RubyGems.org."
sidebar_position: 3
---

# Releasing the Gem

Catalyst is published to **RubyGems.org** via two manually dispatched GitHub workflows: a stable release from `main` and a beta release from `beta`.

## Stable Release — `release-cm-gem.yml`

**Workflow name**: Release gem to RubyGems
**Trigger**: Manual (`workflow_dispatch`) — must run on the `main` branch

### Input

| Input       | Type   | Options                  | Default | Description                                        |
| ----------- | ------ | ------------------------ | ------- | -------------------------------------------------- |
| `bump_type` | choice | `patch`, `minor`, `major` | `patch` | Semantic version segment to bump via `gem-release` |

### Pipeline

```
build (main branch only)
  ├─ Checkout with MARVIN_GH_PAT
  ├─ Check release protection           → stops here if approvals aren't enforced
  ├─ Set up Ruby 3.4 + bundler cache
  ├─ gem install gem-release
  ├─ gem bump --version <bump_type>     → updates lib/catalyst/version.rb
  ├─ bundle install                     → refreshes Gemfile.lock
  └─ Commit & push to main              → "Add bundle files"

release (needs: build)
  ├─ Checkout + git pull
  ├─ gem build better-platforms-catalyst.gemspec
  ├─ Read version from Catalyst::VERSION → exposed as job output
  └─ gem push to RubyGems.org (trusted publishing, OIDC, no API key)

changelog (needs: release)
  └─ Calls changelog-release.yml with version=v<version>
     → AI release notes, GitHub Release, docs update, Slack notification
     (see [Release Notes & Notifications](./release-changelog.md))
```

### Publishing to RubyGems.org

Both release workflows push with [trusted publishing](https://guides.rubygems.org/trusted-publishing/):
`rubygems/configure-rubygems-credentials` swaps the job's GitHub OIDC token for a short-lived push key, so no
RubyGems API key is stored in GitHub. Set it up once on RubyGems.org (gem → *Trusted publishers*) for
`commutatus/catalyst`, environment `release`, with one entry per workflow file: `release-cm-gem.yml` and
`release-beta-gem.yml`.

### Release protection

Before anything is bumped or published, both workflows run `.github/scripts/check_release_protection.sh`, which stops the
release unless GitHub enforces all of these:

- The `release` environment requires a reviewer, with **Prevent self-review** on.
- The branch being released (`main` or `beta`) requires a pull request with at least one approval.

Set them under **Settings → Environments → release** and **Settings → Rules → Rulesets**. The check only catches settings
that were turned off or never set: someone who can push to the branch could remove it, so the settings are the protection.

### Secrets & Variables

| Name               | Kind    | Purpose                                      |
| ------------------ | ------- | -------------------------------------------- |
| `MARVIN_GH_PAT`    | secret  | Checkout and push version-bump commits       |
| `OPENROUTER_API_KEY`, `SLACK_WEBHOOK_URL` | secret | Passed through to the changelog workflow |

## Beta Release — `release-beta-gem.yml`

**Workflow name**: Release beta gem to RubyGems
**Trigger**: Manual (`workflow_dispatch`) — must run on the `beta` branch

### How Beta Versioning Works

1. Reads the base version from `Catalyst::VERSION` and strips any existing `.beta` suffix
2. Counts existing git tags matching `v<base>.beta*` to determine the next beta number
3. Writes `<base>.beta<N>` into `lib/catalyst/version.rb` (e.g. `7.2.26.beta1`, `7.2.26.beta2`, …)
4. Commits the version bump to `beta`, builds the gem, and pushes it to RubyGems.org as a prerelease
5. Creates a GitHub **pre-release** tag `v<base>.beta<N>` via `softprops/action-gh-release`

Beta releases do not trigger the changelog workflow — they are pre-releases for testing only.

## Notes

- Both workflows abort early if dispatched from the wrong branch (`main` / `beta` respectively)
- `bundle config set frozen false` is set before `bundle install` so `Gemfile.lock` can be updated during the bump
- The stable release's changelog step runs **after** the gem is pushed, so a changelog failure never blocks the gem publish

## Related

- [Release Notes & Notifications](./release-changelog.md)
- [Local setup](./local-setup.md)
