# Catalyst Config

Catalyst Config is the mechanism cm-admin uses to bundle and sync deploy configuration files (like `.hatchbox/`) from the gem into your application. It works like Rails migrations — but for config files instead of database schema.

## How It Works

```
catalyst-config/          ← gem source (ships with cm-admin)
  .hatchbox/              ← synced to app_root/.hatchbox/
  (any future config)     ← synced to app_root/<name>
```

1. The gem stores all deploy config files in `catalyst-config/` at the gem root
2. `rake cm_admin:config:sync` copies everything inside `catalyst-config/` to your app root
3. A `.catalyst-config` marker file at your app root records the synced version
4. On every boot in development, cm-admin compares the marker version against the gem's `CONFIG_VERSION` and warns if they differ

## Version Tracking

A single constant — `CmAdmin::CONFIG_VERSION` in `lib/cm_admin/version.rb` — tracks the config version. The gem team bumps this number whenever any file inside `catalyst-config/` changes.

```ruby
module CmAdmin
  VERSION = '7.2.25'
  CONFIG_VERSION = '1.0.0'
end
```

The `.catalyst-config` marker file at the app root contains the version that was last synced:

```
1.0.0
```

## Available Tasks

| Task | Command | Description |
|------|---------|-------------|
| Sync | `rake cm_admin:config:sync` | Copies everything from `catalyst-config/` to app root and writes the marker |
| Check | `rake cm_admin:config:check` | Fails (non-zero exit) if config is out of date — use in CI |

## Boot Check

In development, cm-admin checks config sync on every boot. If the marker version is stale or missing, you'll see:

```
⚠️  Catalyst Config is out of date
  Run `rake cm_admin:config:sync` and commit the changes.
```

This never runs in production and never syncs automatically — you must run the sync task manually and commit the result.

## Workflow for App Developers

When updating the cm-admin gem:

1. Run `bundle update cm-admin`
2. Start the app — if the boot warning appears, run `rake cm_admin:config:sync`
3. Commit the synced files (e.g. `.hatchbox/`, `.catalyst-config`)
4. Deploy

For CI, add a check after `bundle update`:

```bash
bundle exec rake cm_admin:config:check
```

This fails the build if config is out of date, preventing deploying stale config.

## Workflow for Gem Developers

### Adding a New Config File or Folder

1. Create the file or folder inside `catalyst-config/`:

```
catalyst-config/
  .hatchbox/           ← existing
  .new-tool/           ← new — just drop it in
    ├── setup.sh
    └── config.yml
```

2. Bump `CONFIG_VERSION` in `lib/cm_admin/version.rb`:

```ruby
module CmAdmin
  VERSION = '7.2.25'
  CONFIG_VERSION = '1.1.0'  # ← bump this
end
```

3. Commit and release a new gem version

That's it — no code changes needed. All apps will get the sync warning on next boot and `rake cm_admin:config:sync` will copy the new files to their app root.

### Modifying an Existing Config File

1. Edit the file inside `catalyst-config/` (e.g. `catalyst-config/.hatchbox/lib/config.rb`)
2. Bump `CONFIG_VERSION`
3. Commit and release

### Important Notes

- **Sync is destructive**: `sync!` removes existing files at the target before copying. Any app-local modifications to synced files will be overwritten.
- **Version bumps are mandatory**: If you change a file in `catalyst-config/` without bumping `CONFIG_VERSION`, apps won't know to sync.
- **Commit after syncing**: The synced files must be committed to the app's git repo — deploy platforms like Hatchbox read from git, not from the gem at boot time.

## Current Contents

| Path | Purpose |
|------|---------|
| `catalyst-config/.hatchbox/` | Hatchbox deployment scripts with Slack notifications |

See [HatchboxScripts](./HatchboxScripts.md) for details on the `.hatchbox/` config.
