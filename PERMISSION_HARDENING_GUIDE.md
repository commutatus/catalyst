# Permission Hardening Guide

This document describes the cm-admin permission hardening work done to close destructive-scope bypasses and make permission-cache invalidation trustworthy even with direct DB writes. It is written so the same pattern can be applied to any model.

---

## Problem

Permission rows (`cm_permissions`) store a `scope_name` that is taken from HTTP parameters or spreadsheet imports and later invoked directly as a Ruby method on the model:

```ruby
# OLD generated policy resolve (before hardening)
permission.send(permission.scope_name)  # e.g. "delete_all" → destructive!
```

Because `scope_name` was trusted:

- **Unsafe scopes reached destructive ActiveRecord methods** (`delete_all`, `update_all`, `insert_all`, …) or unknown methods.
- A missing/blank/unknown scope silently resolved to `scope.all` (every record).
- Cache keys used `updated_at` alone, so direct-SQL permission writes (`update_all`, `upsert_all`, console, another service) did not invalidate the in-memory permission cache until the role row itself was touched.

---

## Solution Overview

| Layer | What it does |
|-------|--------------|
| **Write-time allowlist** | `CmPermission` validation rejects unknown/malformed/forbidden scopes before `save`. |
| **Batch validation** | `CmPermission.validate_scopes!` validates whole batches before `upsert_all` / `insert_all`. |
| **Read-time fail-closed resolution** | `CmAdmin::PermissionScopes.resolve` returns `scope.none` (not `all`) for any denied scope. |
| **DB-triggered cache invalidation** | `pg_trunk` row triggers on `cm_permissions` bump `cm_roles.permissions_version` on INSERT/UPDATE/DELETE. A statement trigger covers `TRUNCATE`. |
| **Immutable indexed cache** | `CmAdmin::PermissionSet` caches plain permission hashes keyed by `role id + permissions_version + updated_at`. |

### Guarantees after hardening

- A blank scope no longer means "full access" — it resolves to `none`.
- Unknown scopes resolve to `none`, never `all`.
- Destructive scope names (`delete_all`, `update_all`, …) are rejected at write time and denied at read time.
- Direct DB writes to `cm_permissions` invalidate the cached permission set within TTL (the trigger bumps `permissions_version`).

---

## Files Changed

### Core gemspec / loader

**`cm_admin.gemspec`**
```ruby
spec.add_dependency "pg_trunk", ">= 0.2.0"
```

**`lib/cm_admin.rb`**
```ruby
require "pg_trunk"
require "cm_admin/pg_trunk_registry_compatibility"
```

### New central scope module

**`lib/cm_admin/permission_scopes.rb`** — allowlist resolver:

```ruby
module CmAdmin
  module PermissionScopes
    SCOPE_NAME_FORMAT = /\A[a-z][a-z0-9_]*\z/

    FORBIDDEN_SCOPES = %w[
      delete_all destroy_all update_all insert_all upsert_all
      delete_by destroy_by touch_all update_columns update_column
      unscoped find_by_sql
    ].freeze

    # true when the scope may be dispatched for model/action
    def allowed?(scope_name, model: nil, action_name: nil) ... end

    # fail-closed: returns scope.none for missing/unknown/forbidden scopes
    def resolve(scope, permission, model: nil, action_name: nil) ... end
  end
end
```

### Model allowlist

**`lib/cm_admin/model.rb`**

- Added `FORBIDDEN_PERMISSION_SCOPES` constant.
- Added `allowed_permission_scopes(action_name)` — immutable allowlist derived from declared `policy_scopes` (plus associated model scopes for tab actions), minus forbidden names.
- Added `permission_scope_allowed?(scope_name, action_name)`.
- Added `associated_model_for(action)` — resolves tab actions declared by association name (e.g. `user_pat_tokens` → `ApiToken`), rescuing `NameError`/`ArgumentError`.
- Generated policy `resolve` now calls `CmAdmin::PermissionScopes.resolve` instead of `scope.send(scope_name)`.

### Permission model validation

**`app/models/cm_permission.rb`**

```ruby
validates :action_name, presence: true, uniqueness: {scope: %i[ar_model_name cm_role_id]}
validate :scope_name_must_be_allowed

# class methods
def scope_allowed?(ar_model_name, action_name, scope_name)
  # blank allowed only for hidden create/update; otherwise checks allowlist
end

def validate_scopes!(attributes_list)
  # validates a whole batch before upsert_all / insert_all
end
```

Blank scopes are allowed only for hidden `create`/`update` permissions (created automatically when `new`/`edit` is toggled). Everything else must pass `allowed?`.

### Role update with validation + version bump

**`app/models/cm_role.rb`**

`update_permissions` is now transactional:

```ruby
transaction do
  lock!
  # compute deduped changes
  CmPermission.validate_scopes!(changes)
  CmPermission.where(...).delete_all     # deletions
  CmPermission.upsert_all(changes, ...)  # insert/update
  touch                                  # fallback cache key
  reload                                 # avoid stale object
end
```

### Permission cache (immutable, indexed, hashed)

**`app/models/cm_admin/permission_set.rb`**

- Permissions are stored as immutable `Data` objects (`Permission`) indexed by `[ar_model_name, action_name]`.
- Cache key is versioned:

```ruby
"cm_permissions:v2:#{role.id}:#{permissions_version}:#{updated_at}"
```

- `Rails.cache.fetch` stores plain hashes (not ActiveRecord objects).
- On cache read failure it falls back to loading fresh (never takes authorization down).
- Repeated lookups hit the in-memory index — zero SQL queries (confirmed by benchmark: ~277× faster).

### Helpers

**`app/helpers/cm_admin/permission_helper.rb`**
- `cm_permission_scoped_records(model_class)` now uses `PermissionScopes.resolve` → fail-closed `scope.none`.

**`lib/cm_admin/view_helpers/widget_helper.rb`**
- `apply_permission_scope(ar_object)` uses `PermissionScopes.resolve` instead of blindly `public_send(scope_name)`.

### View

**`app/views/cm_admin/roles/permissions.html.slim`**
- Tab-action scope lists now resolved through `model.associated_model_for(action)`.

### Controller action pre-authorization

**`app/services/cm_admin/actions/record.rb`**
- `show`/`history` authorize before fetching, so denied users get access-denied redirects instead of 404.

**`app/services/cm_admin/actions/record_helpers.rb`**
- `authorize_with_policy` is defensive when `Record` is unit-tested with a bare controller object.

### Migration & generator

**`feature-app/db/migrate/20261028000000_add_cm_permission_versioning.rb`** and
**`lib/generators/cm_admin/add_cm_permission_versioning_generator.rb`** +
**`lib/generators/cm_admin/templates/migrations/add_cm_permission_versioning.tt`**

The migration:

1. Bootstraps the `pg_trunk` registry table (required before `create_function`).
2. Adds `cm_roles.permissions_version` bigint, not null, default 0.
3. Creates functions `cm_admin_bump_permissions_version()` and `cm_admin_bump_all_permissions_versions()`.
4. Creates `AFTER INSERT/UPDATE/DELETE` row triggers on `cm_permissions`.
5. Creates `AFTER TRUNCATE` statement trigger (DML triggers do not fire on `TRUNCATE`).
6. Backfills blank `scope_name` to `all` for old rows (preserves prior behavior; unknown scopes are denied at read time).

### Rails 8.1 pg_trunk compatibility

**`lib/cm_admin/pg_trunk_registry_compatibility.rb`**

Rails 8.1 made `SchemaMigration.create_table`/`drop_table` instance methods, so pg_trunk's class-method hooks no longer register the `pg_trunk` registry table. This module:

- Prepends compatibility to `ActiveRecord::SchemaMigration` (`create_table`/`drop_table`).
- Prepends compatibility to `ActiveRecord::Schema.singleton_class` (`define` and `[]`), because `db:schema:load` evaluates `schema.rb` before the schema-migration table exists, and pg_trunk's registry FK references `schema_migrations`.
- Is idempotent (creates the table only if absent).

### Docs

**`docs-site/docs/3. Features/RoleManagement.md`** and **`.devin/rules/cm-admin.md`**
- Documented fail-closed `cm_permission_scoped_records`.
- Documented scope naming rules and the versioning migration.
- Documented `CmCurrent.user_permissions` in-memory index.

### Install generator fix

**`lib/generators/cm_admin/install_role_generator.rb`**
- Default Admin role permissions now created with `scope_name: "all"` (blank scopes would be rejected by the new validation).

---

## How to Apply to Any Model

### 1. Declare allowed scopes on the model

In the model's `cm_admin` block:

```ruby
cm_admin do
  policy_scopes [
    {display_name: "Full Access", scope_name: "all"},
    {display_name: "Published Only", scope_name: "published"},
    {display_name: "User Only", scope_name: :only_current_user}
  ]
end
```

Scope names must match `\A[a-z][a-z0-9_]*\z` and correspond to ActiveRecord scopes on the model. They are checked both at write time (permission save) and read time (scope resolution).

### 2. Run the versioning migration

```bash
rails generate cm_admin:add_cm_permission_versioning
rails db:migrate
```

This adds `cm_roles.permissions_version` and the pg_trunk triggers/functions.

### 3. Validate permission imports

If you import permissions (spreadsheets, jobs, console), run scopes through `CmPermission.validate_scopes!` before bulk insert:

```ruby
CmPermission.validate_scopes!(permission_attributes_list)
CmPermission.insert_all(permission_attributes_list)
```

### 4. Scope resolution is now fail-closed

`cm_permission_scoped_records(Model)` returns `Model.none` for:

- no permission
- blank scope
- unknown scope
- forbidden scope

Only declared scopes (and `all`) are dispatched.

---

## pg_trunk Notes

- pg_trunk stores object metadata in a `pg_trunk` table with a FK to `schema_migrations`. That table is created automatically on fresh apps but must be bootstrapped when adding pg_trunk to an existing app (see compatibility module above).
- `db/schema.rb` will contain `create_function` / `create_trigger` calls. Do not hand-edit these; regenerate with `rails db:schema:dump`.
- Row triggers fire for INSERT/UPDATE/DELETE from **any** client (Rails, raw SQL, psql, another service).
- `TRUNCATE` is covered by a separate statement trigger.
- Triggers can be bypassed by `SET session_replication_role = 'replica'` or by `ALTER TABLE ... DISABLE TRIGGER` (requires superuser/table owner). Those are operational/DB-admin risks, not app-level authorization bypasses.

---

## Residual Risks — Setup Is Not 100% Fail-Safe

| Risk | Why it remains | Mitigation |
|------|---------------|------------|
| Triggers disabled / dropped | Requires DB superuser or table owner | DB-level grants, audit, restrict superuser access |
| `session_replication_role = 'replica'` | Disables triggers for the session | Restrict who can set replication role |
| Raw SQL on tables other than `cm_permissions` | Triggers only live on `cm_permissions` | App-level scope validation is the security boundary |
| Stale in-memory role object | AR object not refreshed after direct SQL | `reload` after `update_permissions`; cache key uses `permissions_version` |
| Row-trigger overhead / lock contention | Per-row trigger on every permission write | Acceptable for permission writes (low volume); monitor under heavy import |
| Unknown model permissions | Scopes not declared are denied | Review `policy_scopes` declarations across models |
| App-level scope validation is the boundary | Triggers fix cache correctness, not authorization | Scope allowlist + fail-closed `resolve` is the real security fix |

**Bottom line:** pg_trunk fixes *cache correctness* on direct DB writes. The *authorization security* comes from the scope allowlist at write time and fail-closed `none` resolution at read time. Together they make accidental or opportunistic destructive-scope bypasses very unlikely, but no software setup is 100% fail-safe.

---

## Verification Checklist

- [ ] `pg_trunk >= 0.2.0` in `Gemfile` / gemspec
- [ ] `require "pg_trunk"` and compatibility module loaded
- [ ] `rails generate cm_admin:add_cm_permission_versioning` ran
- [ ] `db:schema:load` succeeds on a fresh test DB (registry bootstrapped before schema block)
- [ ] `cm_roles.permissions_version` column exists
- [ ] Triggers exist on `cm_permissions`:

```sql
select tgname from pg_trigger where tgrelid='cm_permissions'::regclass and not tgisinternal;
-- expect: cm_permissions_version_insert, _update, _delete, _truncate
```

- [ ] Scope validation rejects `delete_all`, `update_all`, `unknown_scope`, blank (except hidden create/update)
- [ ] `cm_permission_scoped_records` returns `.none` for denied scopes
- [ ] `PermissionSet.for_role` cache invalidates after direct SQL `INSERT`/`UPDATE`/`DELETE`/`TRUNCATE`
- [ ] Benchmark retained: indexed lookup ~277× faster than legacy relation lookups
