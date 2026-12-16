---
title: "Releasing the Gem"
sidebar_label: 💎 Releasing the Gem
description: "How Catalyst is published to the private CM Gems registry."
sidebar_position: 3
---

# Releasing the Gem

Catalyst is published to the private **CM Gems** registry via two manually dispatched GitHub workflows: a stable release from `main` and a beta release from `beta`.

## Stable Release — `release-cm-gem.yml`

**Workflow name**: Bump Gem to CM Gems
**Trigger**: Manual (`workflow_dispatch`) — must run on the `main` branch

### Input

| Input       | Type   | Options                  | Default | Description                                        |
| ----------- | ------ | ------------------------ | ------- | -------------------------------------------------- |
| `bump_type` | choice | `patch`, `minor`, `major` | `patch` | Semantic version segment to bump via `gem-release` |

### Pipeline

```
build (main branch only)
  ├─ Checkout with MARVIN_GH_PAT
  ├─ Set up Ruby 3.4 + bundler cache
  ├─ gem install gem-release
  ├─ gem bump --version <bump_type>     → updates lib/catalyst/version.rb
  ├─ bundle install                     → refreshes Gemfile.lock
  └─ Commit & push to main              → "Add bundle files"

release (needs: build)
  ├─ Checkout + git pull
  ├─ gem build better-platforms-catalyst.gemspec
  ├─ Read version from Catalyst::VERSION → exposed as job output
  └─ ./upload.sh $CM_GEMS_PASSWORD $CM_GEMS_HOST

changelog (needs: release)
  └─ Calls changelog-release.yml with version=v<version>
     → AI release notes, GitHub Release, docs update, Slack notification
     (see [Release Notes & Notifications](./release-changelog.md))
```

### Secrets & Variables

| Name               | Kind    | Purpose                                      |
| ------------------ | ------- | -------------------------------------------- |
| `MARVIN_GH_PAT`    | secret  | Checkout and push version-bump commits       |
| `CM_GEMS_PASSWORD` | secret (`release` environment) | Credential for uploading to the private gem host; only the release jobs can read it |
| `CM_GEMS_HOST`     | var     | Hostname of the private gem registry         |
| `OPENROUTER_API_KEY`, `SLACK_WEBHOOK_URL` | secret | Passed through to the changelog workflow |

## Beta Release — `release-beta-gem.yml`

**Workflow name**: Release Beta Version to CM Gems
**Trigger**: Manual (`workflow_dispatch`) — must run on the `beta` branch

### How Beta Versioning Works

1. Reads the base version from `Catalyst::VERSION` and strips any existing `.beta` suffix
2. Counts existing git tags matching `v<base>.beta*` to determine the next beta number
3. Writes `<base>.beta<N>` into `lib/catalyst/version.rb` (e.g. `7.2.26.beta1`, `7.2.26.beta2`, …)
4. Commits the version bump to `beta`, builds the gem, and pushes to CM Gems
5. Creates a GitHub **pre-release** tag `v<base>.beta<N>` via `softprops/action-gh-release`

Beta releases do not trigger the changelog workflow — they are pre-releases for testing only.

## Notes

- Both workflows abort early if dispatched from the wrong branch (`main` / `beta` respectively)
- `bundle config set frozen false` is set before `bundle install` so `Gemfile.lock` can be updated during the bump
- The stable release's changelog step runs **after** the gem is pushed, so a changelog failure never blocks the gem publish

## Related

- [Release Notes & Notifications](./release-changelog.md)
- [Local setup](./local-setup.md)
