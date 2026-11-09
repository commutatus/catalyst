# Catalyst rename: Phase 0 spike

These specs test the compatibility mechanisms the CmAdmin → Catalyst rename depends on, before any
production code is renamed. They use throwaway constants and tables, change nothing outside their
own examples, and pass on both appraisals (Rails 8.0 and 8.1).

```bash
cd feature-app
bundle exec rspec spec/catalyst_rename
```

| Spec                               | Question it answers                                                                                                                                |
| ---------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| `zeitwerk_namespace_alias_spec.rb` | Can the real namespace be `Catalyst`, with `CmAdmin = Catalyst`, while host apps keep their `cm_admin/` directories?                               |
| `compat_view_spec.rb`              | Can a renamed table stay readable and writable under its old name through a Postgres view, during a rolling deploy?                               |
| `model_synonyms_spec.rb`           | What still resolves through a model constant alias (`CmRole = CtRole`), and what needs extra code: polymorphic types, GlobalIDs, jobs, columns?  |

## Findings

### Namespace alias works with Zeitwerk

With `Catalyst` defined in `lib/` and `CmAdmin = Catalyst`, host files under `cm_admin/` and engine
files under `catalyst/` autoload, reload and eager load into the one module. A host file still
shadows the engine file of the same name, as the host's `CmAdmin::ApplicationController` does today.
Zeitwerk and `on_load` hooks report the real name (`Catalyst::UserPolicy`), so anything keyed on
constant paths must use the new name.

### Compatibility views work, with three conditions

`ALTER TABLE cm_roles RENAME TO ct_roles` plus `CREATE VIEW cm_roles AS SELECT * FROM ct_roles` keeps
the old model working: create, update and destroy, defaults, foreign keys (which follow the table),
and a view that also renames a column (`ct_role_id AS cm_role_id`). The primary key sequence and
indexes are renamed with the table. Conditions:

1. **Copy the column defaults onto the view.** A view column has no default, and Active Record writes
   every column on insert, so a `NOT NULL` column with a default (such as `is_catalyst_ai_enabled`)
   fails without `ALTER VIEW … ALTER COLUMN … SET DEFAULT`. The rename generator must do this for
   every column.
2. **Old code that boots after the rename finds no primary key on the view.** A process that cached
   the schema before the rename keeps working. One that starts against the view (a restart or a new
   pod mid-deploy) gets `primary_key == nil` unless the model declares `self.primary_key = "id"`. A
   final 9.x release should declare it on every engine model before any app runs the rename.
3. **`schema.rb` does not dump views.** The views exist wherever the migration ran, but an
   environment rebuilt with `db:schema:load` will not have them. That only matters for external
   readers (BI tools, raw SQL, other services). Apps that need the views everywhere must switch to
   `structure.sql` or the `scenic` gem.

### Model, column and class-name synonyms

- **Constant aliases** (`CmRole = CtRole`) resolve everywhere Rails uses `constantize`: legacy
  polymorphic `*_type` values on the `belongs_to` side, legacy GlobalIDs in queued Sidekiq and
  Active Job arguments, and queued jobs whose class was renamed.
- **Querying from the parent side misses legacy polymorphic rows** (`role.notes` filters on
  `notable_type = 'CtRole'`). Keeping `polymorphic_name` at the old name until the data is backfilled
  finds every row. Once the alias is removed, unbackfilled rows raise `NameError`, unless
  `polymorphic_class_for` maps the old names.
- **Everything Rails derives from the class name changes**: form param keys (`cm_role[…]`), i18n keys
  (`activerecord.models.cm_role`) and cm-admin's routes and route helper names (`/cm_admin/cm_roles`,
  `cm_index_cm_role_path`), which `routes.rb` builds from `model.name`. Stored paths such as
  `cm_roles.default_redirect_path` and its `/cm_admin/users` default also contain them.
- **`alias_attribute`** covers reads, writes, `where`, `find_by`, `pluck`, `order`, `group`,
  `update_all` and `insert_all`, with no deprecation warnings on Rails 8.0 or 8.1.
- **Two `belongs_to` on one foreign key** (`cm_role` and `ct_role`) work interchangeably for reads,
  `where`, `joins` and `includes`.

## Decisions for Phase 1

Recommendations are in brackets.

1. **Gem name** [`catalyst-admin`, with `require "catalyst"`]. `catalyst` is taken on rubygems.org
   by an unrelated 2011 gem. That only matters if a host Gemfile lists the private source globally
   instead of in a `source … do` block, but a free name removes the risk.
2. **Top-level module** [`Catalyst`]. Check client apps for an existing `Catalyst` constant.
3. **Model and table prefix** [`Ct`/`ct_`, already used by 10 tables]. Namespacing models as
   `Catalyst::Role` would share the namespace with host concerns (`CmAdmin::BlogCategory` becomes
   `Catalyst::BlogCategory`), so a host model could collide with an engine model.
4. **DSL names** (`cm_admin do` plus about 40 `cm_` methods: `cm_index`, `cm_section`,
   `cm_string_field`, `cm_dropdown_filter`, …) [`catalyst do`, and drop the prefix inside the block,
   since the DSL already uses unprefixed `tab`, `column`, `filter` and `field`; the old names stay as
   aliases]. A bare `new` is legal but reads oddly; `new_form` or keeping `cm_new` as the one
   exception is a judgement call.
5. **URLs and route helper names** [keep `/cm_admin/cm_roles` style paths through a per-model route
   name, and redirect later if ever]. Changing them breaks bookmarks, links in sent emails, stored
   `default_redirect_path` values and host code that calls the helpers.
6. **Polymorphic and stored class names** [keep writing the old names until a backfill task has run,
   then switch]. Also covers `cm_permissions.ar_model_name` and `ct_page_views.ar_model_name`.
7. **`users.cm_role_id`** [never rename physically; expose `ct_role_id` with `alias_attribute`].
8. **Compatibility views** [created by default; `structure.sql` only for apps with external readers].
9. **Bridge release** [ship 9.3 first, with `Catalyst = CmAdmin`, the new DSL names as aliases and
   explicit primary keys on engine models]. Apps can then start writing new names before upgrading,
   and rolling deploys of the rename are safe.
10. **Front-end names** (CSS classes, Stimulus identifiers, importmap pins, `cm_sidebar_scroll`, i18n
    keys `cm_admin.*`) [keep CSS classes; register Stimulus identifiers and importmap pins under both
    names; add i18n fallbacks].
11. **Host overrides found by path** (`app/views/cm_admin/<model>/`, `app/assets/*/cm_admin/custom.*`)
    [keep looking in the old paths as a fallback].
12. **Deprecation window** [warn from 10.0, remove the compatibility layer in 11.0, and keep model
    constant aliases until every app has run the backfill].
