# PR #1554 — Progressive Form Changes

**Branch**: `feat/progressive-form` → `main`
**PR**: https://github.com/commutatus/cm-admin/pull/1554
**Scope**: 80 files changed, ~6,200 insertions, ~1,900 deletions

This document explains every change in the PR, grouped by area.

---

## 1. Progressive (Multi-Step) Forms

The core feature: `cm_new` / `cm_edit` forms can be split into named steps via a
new `step` DSL block. The form renders one step at a time with a stepper at the
top and Back/Next navigation at the bottom.

### DSL changes (`lib/cm_admin/models/`)

- **`dsl_method.rb`** — new `step(name, &)` DSL method, valid only inside `cm_new`
  and `cm_edit` actions. Each `step` block creates a `CmAdmin::Models::Step` and
  routes any `cm_section` / `row` declarations inside it onto that step instead of
  the flat `available_fields` list.
- **`step.rb`** (new) — the `Step` model: holds a name + ordered entities
  (sections/rows). `field_names` flattens all declared fields;
  `field_for_error?(attribute)` maps validation errors back to a step — including
  association errors (`:user` → `:user_id`) and `has_many` `*_ids` collections.
- **`action.rb`** — new `steps` attribute (defaults to `[]`), `progressive?`
  predicate, and `clamp_step_index` to keep a requested index inside
  `0...steps.length`.

### Server-side step state (`app/controllers/concerns/cm_admin/progressive_form_helper.rb`)

Step tracking lives in the Rails session — never in the URL. All keys are scoped
per model/action/record via `SESSION_KEY_PREFIX = 'cm_admin_progressive_form'`
(e.g. `..._demo_form_new_new_step`).

- `save_progressive_form` (POST `/cm_admin/cm_api/save_progressive_form`) — the
  autosave endpoint. Merges submitted attributes into the session draft and
  updates the step index with two rules:
  - `target_step` — an explicit jump (stepper click / error link) may move the
    step anywhere, including backwards.
  - `step` — an ordinary autosave may only move the step forward or keep it, so
    an in-flight request sent before a Next click can't regress the session.
- `clear_progressive_form` (DELETE `/cm_admin/cm_api/clear_progressive_form`) —
  removes the draft, step index, and persisted errors for a prefix. Both routes
  are added in `config/routes.rb`.
- Draft attributes exclude `saved_at` (metadata) and any uploaded-file values —
  `ActionDispatch::Http::UploadedFile` can't survive a session round trip and
  would crash ActiveStorage on the next step.

### New/Edit flow (`app/services/cm_admin/actions/{new,edit,create,update}.rb`)

- `prepare_progressive_form` on GET: if a saved step exists, hydrate the record
  from the session draft and render that step directly (no redirect); otherwise
  clear any stale draft.
- On Next, `advance_to_next_step` saves the draft + next index and redirects to
  the plain form path. Back does the same for the previous index.
- The final step POSTs run the normal `resource_identifier` (Pundit `authorize`)
  + `prepare_resource` + `resource_responder` path — so authorization is checked
  on every step POST, not just the last.
- `step_valid?` validates only the fields on the current step
  (`Step#field_for_error?` does the association-aware matching), so an
  incomplete later step can't block advancing.
- Validation errors are serialized into the session on step redirects
  (`store_progressive_errors` / `restore_progressive_errors`) so they can be
  re-displayed when the target step renders.

### JavaScript controllers (`app/assets/javascripts/cm_admin/controllers/`)

- **`progressive_form_controller.js`** — autosave orchestration:
  - Marks the form dirty on input/change, then autosaves after **10s of
    inactivity** (`AUTOSAVE_INACTIVITY_MS`) — not on every keystroke.
  - `cm:progressive:save-now` triggers an immediate save (manual "Save draft").
  - `turbo:before-visit` fires a `keepalive` save so navigating away doesn't
    lose edits.
  - Tracks in-flight saves (`pendingSaves`) so Discard waits for them to settle
    (`cm:progressive:autosave-idle`) before clearing state.
  - `cm:progressive:discard` suppresses further saves while a discard is in
    progress.
- **`save_draft_controller.js`** — the "Save Draft" button + last-saved label.
  Renders relative time ("Autosaved just now", "Autosaved 5 min ago") refreshed
  every 30s from a `data-cm-form-saved-at` timestamp.
- **`jump_to_step_controller.js`** — used by stepper links and error links:
  POSTs `target_step` to the autosave endpoint, then `Turbo.visit`s the plain
  form URL. This is how a click "teleports" to another step without a query
  param.
- **`discard_form_controller.js`** — shared discard logic for all forms
  (progressive and normal): opens the shared Bootstrap modal
  (`#discardConfirmModal`), resets the form, DELETEs `clear_progressive_form`,
  then navigates back to the form URL / referrer / default redirect /
  `window.history.back()` fallback.

### Views & helpers

- **`lib/cm_admin/view_helpers/form_helper.rb`** —
  - `progressive_stepper` renders the step indicator with a sliding window:
    when steps don't fit, intermediate steps collapse behind an ellipsis
    (`progressive_stepper_ellipsis` + `visible_progressive_step_indexes`). The
    last step shows its label only when active; the first step drops out of the
    window once you're past it.
  - `progressive_step_index_for` / `progressive_step_has_errors?` /
    `progressive_error_step_link` / `progressive_jump_step_data` — wires
    validation errors to clickable step links.
  - `progressive_form_path_for` — the canonical plain form path (no `?step=`).
  - `cm_discard_button`, `cm_form_saved_at`, `cm_relative_time_from` — toolbar
    helpers used on all form pages.
  - `form_with_mentioned_fields` / `set_form_with_sections` accept a
    `progressive:` flag to render only the current step's entities.
- **`app/views/cm_admin/main/_form_submit_buttons.html.slim`** (new) — the
  shared form footer:
  - Progressive forms: hidden `step` field, `Back` (from step 1+), and
    `Next`/check icon on the final step.
  - Normal forms: submit `button` with check icon, plus a split dropdown for
    "Submit and continue" / "Submit and add another" — all icon-first.
  - Replaces the old `input[type=submit]` markup, so specs now target
    `data-behaviour="form_submit"` instead of `input[value=...]`.
- **`_top_navbar.html.slim`** — new form toolbar on `new`/`edit` pages:
  last-saved text, "Save Draft" button, and `cm_discard_button`.
- **`_alerts.html.slim`** — validation errors now link to the step containing
  the field via `progressive_error_step_link`.
- **`app/views/layouts/_discard_confirm_modal.html.slim`** (new) — the shared
  "Discard changes?" Bootstrap modal, rendered once in `cm_admin.html.slim`.
- **`app/views/cm_admin/roles/permissions.html.slim`** — Discard is now a plain
  link to the index page (no native `confirm`).

### Styles (`app/assets/stylesheets/`)

- `base/form.scss` — +233 lines: stepper (sliding window, ellipsis, linked step
  labels), `.cm-error-step-link`, form toolbar, save-state text.
- `components/_buttons.scss` — icon alignment inside buttons.
- `base/dashboard.scss`, `base/table.scss` — minor additions.
- `dependency/flatpickr-year-select-plugin.min.css` — removed a negative margin
  (review feedback).

---

## 2. Autosave & Discard for ALL Forms

The draft/discard machinery isn't progressive-only:

- **Normal `cm_new`/`cm_edit` forms** persist drafts to the same session keys
  (no step index). Revisiting a form after an accidental navigation restores
  your values; a successful create/update clears them.
- **Discard** everywhere uses the shared `#discardConfirmModal` — browser-native
  `confirm()` dialogs are gone.
- **Top toolbar** on all form pages: `Autosaved X ago` text + `Save Draft` +
  `Discard` buttons.

## 3. `form_validation.js` → Stimulus (review feedback)

- **`app/assets/javascripts/cm_admin/modules/form_validation.js`** deleted
  (538 lines) and its registration removed from `modules/index.js`.
- **`form_validation_controller.js`** (new, 342 lines) — same validation logic
  as a Stimulus controller, exporting a reusable `validateForm` for
  `custom_form_submit_controller.js`.
- `auth_sessions_controller.js` — review fixes: `e164` → `e164Number`, dropped
  unused `catch` binding, and a real bug fix: `phoneInput.iti` →
  `phoneInput.itiInstance` (the intl-tel-input instance is stored as
  `itiInstance`, so the `intlTelInputUtils` E164 path was silently broken).
- `select_controller.js` — initializes `window.cmSelect` on elements without an
  `options_url` so plain selects get TomSelect too; minor data-attribute fixes.
- `filter_controller.js` — `setParam` `reduce` replaced with a `for..of` walk
  (review feedback; behavior verified identical).

## 4. Actions::Base Service Refactor (review feedback)

- **`app/services/cm_admin/actions/base.rb`** (new, ~110 lines) — shared
  controller helpers moved into the service layer, organized as focused
  modules that `Base` includes:
  - `record_helpers.rb` — `fetch_ar_object`, `resource_params`,
    `resource_identifier`, `prepare_resource`, nested/attachment param
    building, `authorize_with_policy`
  - `filtering.rb` — `filter_by`, `kanban_filter_by`, `apply_scopes`,
    `setup_filtered_records`, `load_custom_action_records`,
    `validate_selected_ids`, filter redirects
  - `drawer_helpers.rb` — `set_parent_association_from_drawer`,
    `extract_parent_id_from_referer`
  - `progressive_form_helpers.rb` — `prepare_progressive_form`,
    `progressive_form_responder`, `progressive_form_state`/`attributes`,
    `step_valid?`, `advance_to_next_step`, error storage/restore, session keys
  - `page_view_helpers.rb` — `set_current_ct_page_view`, `page_views_for`,
    `default_ct_page_view_url`, `requested_per_page`, column selection
    (`@selected_columns` / `@hidden_columns`)
  - `Base` itself keeps only `initialize`, `resource_responder` and private
    plumbing (`assign_ivar` writes back to controller ivars so views still
    see `@ar_object`, `@filters`, `@current_ct_page_view`, etc.)
- **`resource_controller.rb`** — shrank from ~780 to ~500 lines: only routed
  actions remain, all of which delegate through `actions_service` (a memoized
  `Actions::Base` for the current model/action). No `controller.send(:...)`
  delegation survives.
- **`ct_page_views.rb` concern** — routed actions kept; internals delegate to
  `actions_service`.
- Every action service (`create`, `update`, `edit`, `index`, `destroy`, `bulk`,
  `custom_method`, `custom_action_modal`, `dashboard`, `drawer`, `mentions`,
  `record`, `export`, `import`) now calls moved helpers directly instead of
  `controller.send(...)`.
- **`exports_controller.rb`** — slimmed down to build a `CmAdmin::Actions::Export`
  service; failure path renders a proper alert flash.

## 5. Filter fixes

- **`lib/cm_admin/models/filter.rb`** — `apply_filter_with` restored the
  per-type `filter_with` contract that the advanced-filters work broke:
  dropdown/search scopes get `value`, range/date scopes get `(from, to)` split
  on `" to "`, and the operator `condition` is only passed to advanced-filter
  scopes. (Previously every scope got `(value, condition)`, crashing 1-arity
  custom scopes.)
- **`lib/cm_admin/view_helpers/filter_helper.rb`** —
  `filter_selected_display_text` now resolves labels for single-option
  collections (the `options[1]` guard wrongly required ≥2).
- **`app/views/cm_admin/main/dashboard.html.slim`** — renders the new
  `filters/filters` partial instead of the stale path.

## 6. Feature-app & specs

- **`feature-app/app/models/concerns/cm_admin/demo_form.rb`** — DemoForm is now
  a 7-step progressive form on both `new` and `edit`, exercising every field
  type for specs.
- **`feature-app/db/seeds.rb`** — demo seed data for the progressive flow.
- **Migrations** (new): `create_ct_page_views`, `create_cm_webhook_events`,
  `add_trackable_columns_to_models` — fills gaps where the engine's code
  already required these tables. `schema.rb` regenerated (+2,082 — it was stale
  vs. existing migrations).
- **`spec/support/cm_admin_helpers.rb`** — shared system helpers:
  `fill_in_search_field` (one-shot JS input to avoid Turbo re-render races),
  `click_progressive_next`, `navigate_to_progressive_step`,
  `fill_progressive_step0_required`, `fill_progressive_step_requirements`
  (selects a user radio on Settings), `complete_progressive_form`, and the
  `seed_index_view_state` / `index_view_state` sessionStorage helpers.
- **`progressive_form_back_spec.rb`** (new, 21 examples) — controller-level
  coverage: step persistence, autosave, error-step links, footer icons, sliding
  window, form toolbar.
- **Spec updates for the new behavior**:
  - `demo_forms_spec`, `demo_form_field_inputs_spec` — drive the wizard step by
    step instead of flat forms; fill required fields to advance.
  - `demo_form_controller_spec`, `demo_form_authorization_spec` — POST at the
    final step (`step: 6`) to actually create/update; `belongs_to :user` is
    enforced on the Settings step.
  - `display_if_spec` — navigates to the step containing the field.
  - `demo_form_index_spec`, `export_spec`, `roles_index_spec` — search selector
    updated to `input[data-filter-target="searchInput"]` (filters-v2).
  - `permissions_spec` — discard link instead of a native alert.
  - `filter_helper_spec` — rewritten against the real helper API names.
  - `sort_model_spec` — fixed stale `user_forms.` table-name expectations.
  - `index_preferences/*_spec.rb` — rewritten entirely for the client-side
    sessionStorage view-state feature (Apply/Reset buttons, per-page restore).
    The old specs tested the removed `CmIndexPreference` backend.

## 7. Misc

- **`app/views/cm_admin/main/_alerts.html.slim`**, `_top_navbar`, layout — wire
  the new toolbar/modal/save-state markup.
- **`docs-site/docs/3. Features/ProgressiveForm.md`** (new, 330 lines) —
  user-facing docs for the `step` DSL, session behavior, autosave, and discard.
- `docs-site` `NewDsl.md` / `EditDsl.md` — updated for the new DSL.
- **`lib/cm_admin/model.rb`** — requires `models/step`.
- **`feature-app/Gemfile.lock`** — `cm-admin` version bump sync (8.2.2).

## Verified

Feature-app suite: **532 examples, 0 failures** across every spec file —
progressive backend, demo forms, authorization, filters, sort, permissions,
index preferences, export, MCP, dashboard widgets.

---

# Follow-up — DB-backed drafts (`CtFormDraft`)

Moves progressive-form draft state out of the Rails session cookie and into a
database model, and makes uploaded files survive the step round trip.

**Problem:** the session cookie is limited to ~4 KB. The 7-step DemoForm draft
(attributes + step index + errors) regularly exceeded it, raising
`ActionDispatch::Cookies::CookieOverflow` on `save_progressive_form`. Uploaded
files were also dropped from the draft (`file_value?`), so a file picked on one
step vanished on the next.

**Solution:** a new `CtFormDraft` model (like `CtPageView` — gem model +
`cm_admin:form_draft` generator migration):

- One row per **owner (polymorphic) / `ar_model_name` / `ar_action_name` /
  `record_id`** ('new' or the record id), with a unique index on that context and
  a `RecordNotUnique` retry in the save helper for concurrent autosaves.
- `data` (jsonb) — merged draft attributes (was the `..._draft` session key).
- `step_index` — the current step (was `..._step`).
- `error_report` (jsonb) — pending validation errors (was `..._errors`).
- `saved_at` — autosave timestamp (was inline in the session hash).
- `attachments` (jsonb) — field name → staged ActiveStorage **blob ids**.
  Uploaded files are uploaded to ActiveStorage when a step is posted
  (`CtFormDraft#stage_files!`), attached to the draft's `files` association, and
  re-attached to the in-memory record on render / final submit via the
  ActiveStorage setters (`restore_attachments`), so hydration never writes to
  the DB before the final save.
- Draft rows are created lazily on the first write and destroyed on successful
  submit (`clear_progressive_state`) or discard (`purge_and_destroy` purges the
  staged blobs too). Re-staging a field purges the previous staged blob.

**Files changed:** `app/models/ct_form_draft.rb` (new), generator +
migration template (new), `progressive_form_helpers.rb`,
`progressive_form_helper.rb` (concern), `lib/cm_admin/view_helpers/form_helper.rb`
(`progressive_draft_for` replaces the session-key helpers), `new.rb` / `edit.rb` /
`update.rb` (restore attachments), feature-app migration + schema, spec updates
(session assertions → `CtFormDraft` lookups), new `progressive_form_attachments_spec.rb`
and `spec/models/ct_form_draft_spec.rb`, docs.
