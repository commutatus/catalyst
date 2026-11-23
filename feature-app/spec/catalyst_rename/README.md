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
   fails without `ALTER VIEW … ALTER COLUMN … SET DEFAULT`. The rename migration must do this for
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

### Namespaced engine models (`Catalyst::Role`) need two prerequisites

- **The engine has no namespaced-model support.** 84 string interpolations across 26 files build
  controller and policy constants, routes and route helper names from `model.name`.
  `"Catalyst::Role".tableize` is `catalyst/roles`, the route helper would be
  `cm_index_catalyst/role`, and defining the generated controller raises
  `NameError: wrong constant name Catalyst::RoleController` at boot.
- **Host concerns share the namespace.** Each host model's admin concern is `CmAdmin::<Model>`, which
  becomes `Catalyst::<Model>`. A host model named `Role`, `Comment`, `Permission`, `Notification`,
  `Prompt` or `Setting` gets a concern with the same constant as the engine model, and the host file
  silently replaces the engine model (see `zeitwerk_namespace_alias_spec.rb`).

### Client app work if engine models become `Catalyst::Role`

Measured on `feature-app`, which uses the engine the way a client app does.

**Required when upgrading (only in apps that do these things; the engine can detect each at boot):**

- **Overriding an engine model with a file of the same name** (`feature-app/app/models/api_token.rb`
  and `otp_request.rb`).
  A host file only shadows the engine's while both are at the same path, so the override has to move
  to `app/models/catalyst/`, or be done by reopening the class instead.
- **Including an engine concern whose name becomes a model** (`include CmAdmin::ApiToken`).
  `CmAdmin::ApiToken` becomes the model class itself, which Ruby refuses to include, and no alias can
  fix that. The line changes to `include Catalyst::Admin::ApiToken`. In practice it comes with the
  previous item: apps include the engine concern because they override the engine model.
- **A host model whose name matches an engine model's new short name** (`Role`, `Permission`,
  `Comment`, `Prompt`, `CronJob`, `EmailLog`, `SupportTicket`, `UserGroup`, `PageView`, …) and has an
  admin concern. The concern must move to the new namespace. `feature-app` has none.

**Mechanical, done by a codemod before 11.0** (old names keep working through aliases until then):

- Admin concerns moved to their own namespace (such as `Catalyst::Admin::BlogPost`): 15 files and
  15 `include` lines. Required by 11.0, because every new engine model could otherwise collide with a
  host model of the same name.
- `cm_admin do` and the 8 prefixed DSL methods: about 150 lines in 15 files.
- References to engine models (`CmRole` → `Catalyst::Role`): 9 in `app/`, 19 in `config/`, 3 in
  seeds, 152 in specs.
- `CmAdmin.configure`, the `CmAdmin` policy, controller and helper modules, and the Gemfile entry.

**Run once per app:** the stored class name backfill (before the aliases are removed) and, if wanted,
the table rename migration.

**MCP tool names change** (`cm_role_list` becomes `role_list`, see decision 7). Existing connectors
and any prompts that name tools need updating.

### Re-checked after merging `main` (v9.5.1)

The 27 spike examples still pass. Changes on `main` that the rename has to cover:

- **New engine models:** `CmOauthClient`, `CmOauthGrant` and `CmOauthToken` (MCP OAuth) become
  `Catalyst::OauthClient`, `Catalyst::OauthGrant` and `Catalyst::OauthToken`. `RubyLlmUsage` is new
  and unprefixed; `CtCostTracking` is gone. There are now 29 `cm_`/`ct_` tables, and the engine-owned
  columns to rename include `cm_oauth_client_id` (2 tables) and `cm_oauth_grant_id`.
- **View components** (`CmAdmin::UI::*`, 19 files in `app/components/cm_admin/`) load through
  `CmAdmin::ComponentsInflector`, which only maps `ui` to `UI` inside a folder named `cm_admin`. It
  must also match `catalyst`, and keep matching `cm_admin` for host components and previews.
- **Host-facing testing helpers:** host specs `require "cm_admin/testing/rspec"`, and CI can run
  `rails cm_admin:verify`. Both need to keep working: a require shim at the old path and a rake
  namespace alias, like the other `cm_admin:` tasks (`install_migrations`, `scss`, `deploy_config`).
- **Engine migrations are installed by `rails cm_admin:install_migrations`** (`MigrationInstaller`)
  rather than one generator per change, so the table rename migration ships the same way.

## Decisions

### Agreed

1. **Gem name:** `catalyst`. `catalyst` is also an unrelated 2011 gem on rubygems.org, so host
   Gemfiles must take it from the private server in a `source "…" do` block, and the gemspec should
   set `allowed_push_host` so it cannot be pushed to rubygems.org by mistake.
2. **Top-level module:** `Catalyst`, with `CmAdmin = Catalyst` kept as an alias.
3. **DSL:** `catalyst do`, with the prefix dropped from the 8 host-facing methods: `cm_index`,
   `cm_show`, `cm_new`, `cm_edit`, `cm_destroy`, `cm_dashboard`, `cm_section` and `cm_show_section`
   become `index`, `show`, `new`, `edit`, `destroy`, `dashboard`, `section` and `show_section`. None of
   them clashes with an existing method on `CmAdmin::Model`, and the DSL already uses unprefixed
   `tab`, `row`, `column`, `filter` and `form`. The old names stay as aliases. The `cm_*_field` and
   `cm_*_filter` methods are internal view helpers, not DSL, and can be renamed freely.
4. **URLs and route helper names:** keep the current paths (`/cm_admin/cm_roles`) through a per-model
   route name.
5. **Stored class names** (polymorphic `*_type`, `ar_model_name`): keep writing the old names until a
   backfill task has run, then switch.
6. **`users.cm_role_id`:** never renamed physically; `catalyst_role_id` is a Ruby alias.
7. **MCP tool names:** drop the `Catalyst::` prefix (`Catalyst::Role` → `role_list`), and flatten any
   other namespace with underscores (`Billing::Invoice` → `billing_invoice_list`). Breaking existing
   connectors is accepted. Nothing checks tool names for duplicates today, and a host model `Role`
   would also produce `role_list`, so the engine must check at boot: the host model keeps the plain
   name, and the engine's tool falls back to `catalyst_role_list` with a logged warning. The same check
   covers names truncated to the 64-character limit.

8. **Model naming:** namespaced, `Catalyst::Role`, `Catalyst::Permission`, `Catalyst::Comment` and so
   on. Details:
   - Every engine model is namespaced, including the four that are unprefixed today:
     `Catalyst::ApiToken`, `Catalyst::OtpRequest`, `Catalyst::Translation` and
     `Catalyst::RubyLlmUsage`. Host apps can then have their own `ApiToken`, `OtpRequest` or
     `Translation` (common with Mobility or Globalize). `RubyLlmUsage` keeps the `ruby_llm_usages`
     table, which follows RubyLLM's conventions rather than ours. Spelled
     `ApiToken`, not `APIToken`: the acronym would need an `API` inflection, which applies to the
     whole host app.
   - Tables keep short names through an explicit `self.table_name`, rather than the `catalyst_` prefix
     `isolate_namespace` would add (`Catalyst::Role` → `ct_roles` when renamed, `cm_roles` until then).
   - Foreign keys are named explicitly (`foreign_key: :cm_role_id`), since inside the namespace Rails
     would infer `role_id`.
   - Code inside `module Catalyst` refers to host models with a leading `::` (`::User`, `::Comment`),
     so it can never pick up an engine model of the same short name.
   - Host admin concerns move to `Catalyst::Admin::<Model>` (directory `app/models/concerns/catalyst/admin/`),
     and the engine's own per-model concerns (`CmAdmin::CmRole`) move there too. The old location
     keeps working until 11.0, except for host models that collide with an engine model's short name,
     which must move when upgrading.
   - At boot the engine checks for, and explains how to fix: a host file shadowing an engine model, a
     host concern colliding with an engine model, and duplicate MCP tool names.

9. **Front-end names** (implemented ahead of the rename, so new and existing apps can use either name):
   - **CSS classes** keep the `cm-` prefix. Host stylesheets restyle them, and renaming 56 classes
     would break that silently.
   - **Host custom files** are looked up in `app/assets/{stylesheets,javascripts}/catalyst/custom.*`
     first and `cm_admin/` second (`CmAdmin::ClientAssets`). The install generator now writes them to
     `catalyst/`.
   - **Import name:** the host script is pinned as both `catalyst/custom` and `cm_admin/custom`, so
     either import works; the engine imports `catalyst/custom`.
   - **Layout:** `layout "catalyst"` renders the same layout as `layout "cm_admin"`. The engine's own
     controllers keep `cm_admin` until the module rename, so a host override of that layout still
     applies. The generated host controller uses `catalyst`.
   - **Translation keys:** engine views look up `catalyst.<key>`, then `cm_admin.<key>`, then the
     default (`catalyst_t`). The `i18n-active_record` scope is host configuration and stays as it is;
     database rows under `cm_admin.*` are still found through the fallback.
   - **Browser storage keys** (`cm_sidebar_scroll`, `cm_admin:view_state:`) are renamed with the
     module rename; users' remembered scroll position and view state reset once.

10. **Host view overrides:** no fallback. The rename ships as a major release, so host overrides in
    `app/views/cm_admin/**` must move to `app/views/catalyst/**` when upgrading; the upgrade codemod
    moves them.

### Order of work

Namespaced models need groundwork in the engine before any model is renamed:

1. **Namespaced-model support:** derive controller and policy constants, routes, route helper
   names, view paths, permissions and MCP tool names from one per-model name helper, instead of the
   84 places that interpolate `model.name`. Proved by a namespaced host model in `feature-app`
   (such as `Billing::Invoice`). Useful to client apps in its own right.
2. **Admin concern namespace:** support `Catalyst::Admin::<Model>` alongside `CmAdmin::<Model>`, with
   the boot-time collision checks.
3. **Module rename:** `CmAdmin` → `Catalyst`, with the compatibility aliases.
4. **Model rename:** `CmRole` → `Catalyst::Role` and the rest, with constant aliases and old URLs
   and polymorphic names kept.
5. **Database rename:** the opt-in table rename migration with compatibility views, shipped through
   `rails cm_admin:install_migrations` like other engine migrations, and the stored
   class name backfill.

### Open

11. **Compatibility layer:** with the rename shipping as a major release, which old names keep working
    after the upgrade (if any), and for how long.
12. **Bridge release:** deferred until the decisions above are settled.
