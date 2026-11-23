---
title: Auditing
sidebar_label: 🕵️ Auditing
description: Record which admin action (CRUD, custom or bulk) produced each PaperTrail version.
sidebar_position: 1
---

# Auditing

Catalyst adds `action_type` and `action_name` columns to PaperTrail versions, so you can tell which admin action (edit form, custom action, bulk action, tab) made each change — not just who made it (`whodunnit`) and what changed.

- `action_type` — the kind of operation: `default`, `custom`, `bulk_action` or `tab`
- `action_name` — the specific action: `create`, `update`, `destroy`, or a custom action name like `approve`

Models keep a plain `has_paper_trail`; the engine injects the metadata automatically.

## Quick example

```bash
rails g catalyst:add_audit_metadata_to_versions
rails db:migrate
```

```ruby
PaperTrail::Version.where(action_type: "custom", action_name: "approve")
```

## Setup

### 1. Add the columns to your `versions` table

Run the generator and migrate:

```bash
rails g catalyst:add_audit_metadata_to_versions
rails db:migrate
```

The generator creates a migration that adds `action_type` and `action_name` (both `string`) to `versions`, plus indexes on each for fast filtering:

```ruby
class AddAuditMetadataToVersions < ActiveRecord::Migration[8.1]
  def change
    add_column :versions, :action_type, :string
    add_index :versions, :action_type
    add_column :versions, :action_name, :string
    add_index :versions, :action_name
  end
end
```

If only one of the columns is missing, the generator only adds the missing one.

### 2. That's it

Any model that already declares `has_paper_trail` will now automatically record `action_type` and `action_name` on each version — no changes to the model are needed.

## How it works

1. **`Catalyst::Current`** (Catalyst's `ActiveSupport::CurrentAttributes` store) gains two attributes: `action_type` and `action_name`.
2. **`Catalyst::ResourceController`** sets them at the start of each mutating request:
   - `cm_create` → `action_type: 'default'`, `action_name: 'create'`
   - `cm_update` → `action_type: 'default'`, `action_name: 'update'`
   - `cm_destroy` → `action_type: 'default'`, `action_name: 'destroy'`
   - `cm_custom_action` → `action_type: 'custom'`, `action_name: &lt;the custom action's name&gt;`
   - `cm_bulk_action` → `action_type: 'bulk_action'`, `action_name: &lt;the bulk action's name&gt;`
     They are reset to `nil` at the end of the request.
3. **`has_paper_trail` is auto-wrapped** by the engine. When called on a model, it injects:
   ```ruby
   meta: {
     action_type: ->(_record) { Catalyst::Current.action_type },
     action_name: ->(_record) { Catalyst::Current.action_name }
   }
   ```
   but **only if** the `versions` table actually has those columns (so apps that haven't run the generator are not broken).

## History Page Display

The Catalyst history tab automatically renders the audit metadata. For standard
CRUD operations it shows the usual text (e.g. "Jane updated the Demo Form 2
minutes ago"). For custom and bulk actions it appends **via the \{display name\} \{action type\}**:

> Jane updated the Demo Form via the Approve Custom Action 2 minutes ago
> John updated the Demo Form via the Approve Bulk Action 5 minutes ago

The display name is resolved from the Catalyst action's `display_name` (falling
back to the action name humanized), so it matches what users see on buttons and
modals — no extra configuration needed. The action type label distinguishes
whether the change was made through a custom action or a bulk action.

Versions created through the [MCP server](./mcp-server.md) get a `-via-mcp`
suffix on `action_type` (e.g. `custom-via-mcp`, `default-via-mcp`), while
`action_name` stays the plain action name so it remains directly queryable. The
history tab renders these with a **via MCP** tag.

## Values Reference

| `action_type` | `action_name`   | When                                                                         |
| ------------- | --------------- | ---------------------------------------------------------------------------- |
| `default`     | `create`        | Record created via Catalyst new/create                                       |
| `default`     | `update`        | Record updated via Catalyst edit/update                                      |
| `default`     | `destroy`       | Record destroyed via Catalyst destroy                                        |
| `custom`      | `<action name>` | A Catalyst `custom_action` mutated the record                                |
| `bulk_action` | `<action name>` | A Catalyst `bulk_action` mutated the record                                  |
| `*-via-mcp`   | `<action name>` | Same action run through the MCP server (e.g. `custom-via-mcp`, `default-via-mcp`) |
| `nil`         | `nil`           | Change made outside a Catalyst request (e.g. background job, console, seeds) |

## Overriding / Extending

If a model supplies its own `meta:` for `action_type` or `action_name`, Catalyst respects it and does **not** clobber it:

```ruby
class Order < ApplicationRecord
  has_paper_trail meta: { action_type: ->(_) { 'order_specific' } }
end
# Order's `action_type` will be 'order_specific', not 'default'/'custom'/'bulk_action'.
# `action_name` is still auto-injected from Catalyst::Current.
```

To opt out entirely for a model, pass both keys:

```ruby
has_paper_trail meta: {
  action_type: ->(_) { nil },
  action_name: ->(_) { nil }
}
```

## Recipes

### Query audit history

Because `action_type` and `action_name` are real columns, you can filter and aggregate efficiently:

```ruby
# All versions created by custom actions
record.versions.where(action_type: 'custom')

# All versions of a specific custom action across all records
PaperTrail::Version.where(action_type: 'custom', action_name: 'approve')

# Every update made through the standard edit form
record.versions.where(action_type: 'default', action_name: 'update')

# All bulk action mutations
record.versions.where(action_type: 'bulk_action')

# Audit history for a single custom action
record.versions.where(action_name: 'approve').order(created_at: :desc)
```

## Requirements

- The `paper_trail` gem must be installed and `has_paper_trail` declared on the model.
- The `versions` table must have `action_type` and `action_name` columns (added by the generator above).
- `Current.user` must be set in the request lifecycle (already required by Catalyst for `whodunnit` and `Trackable`).

## Notes

- **Historical versions:** Existing `versions` rows will have `NULL` for `action_type`/`action_name`. Only versions created after the migration is run get populated.
- **Background jobs:** `Catalyst::Current` is request-scoped, so changes made in background jobs record `NULL` for both fields — which is correct, since no HTTP action triggered them.
- **The `has_paper_trail` wrapper is global:** it affects every `ActiveRecord` model in the host app, not just Catalyst DSL models. This is intentional and harmless — models without the `versions` columns simply skip meta injection, and developer-supplied `meta:` is always respected.

## Related

- [Record history](./record-history.md)
- [Trackable](./trackable.md)
