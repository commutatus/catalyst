# How Progressive Forms Work

> A technical deep-dive into the multi-step (`step` DSL) form machinery in cm-admin.
> For usage/DSL guidance see `docs-site/docs/3. Features/ProgressiveForm.md`;
> for the PR-by-PR change log see `PROGRESSIVE_FORM_CHANGES.md`.

## TL;DR

A progressive form is a `cm_new` / `cm_edit` form split into ordered **steps**. Each step
renders as its own screen with a stepper at the top and Back/Next buttons at the bottom.
All values entered across steps accumulate in a **database draft** (`ct_form_drafts`,
one row per user + model + action + record). Nothing touches the target record's table
until the final step is submitted. The JS layer autosaves the draft after 10 s of
inactivity, on manual "Save Draft", and when navigating away; a "Discard" button clears
the draft through a shared modal.

The step index also lives in the draft row — never in the URL — so a page refresh always
returns you to the step you were on.

---

## Architecture at a glance

```
DSL declaration                     ct_form_drafts (DB)
┌──────────────────┐                ┌──────────────────────────────────┐
│ step 'Details' do │                │ owner (polymorphic)              │
│   cm_section ...  │  ──boot──▶    │ ar_model_name / ar_action_name  │
│ end               │                │ record_id ('new' or id)         │
└──────────────────┘                │ data           merged attrs     │
                                    │ step_index     step index       │
                                    │ error_report   pending errors   │
                                    │ attachments    staged blob ids  │
                                    │ saved_at       autosave stamp   │
                                    └──────────────────────────────────┘
                                                    ▲            │
        GET new/edit ── hydrate from draft ────────┘            │
                                                    │            ▼
┌──────────────────────┐   step POSTs (Next/Back)  ┌─────────────────────────┐
│ JS save_draft /      │  ◀─────────────────────── │ resource_controller     │
│ jump_to_step /       │   autosave (fetch)        │  cm_create / cm_update  │
│ discard_form         │  ───────────────────────▶ │   └─ Actions::* service │
└──────────────────────┘                            │      └─ ProgressiveForm │
                                                    │         Helpers        │
                                                    └─────────────────────────┘
```

Five layers cooperate:

| Layer | Files | Job |
| --- | --- | --- |
| DSL | `lib/cm_admin/models/{dsl_method,step,action}.rb` | Turn `step` blocks into `Action#steps` |
| Draft store | `app/models/ct_form_draft.rb` | `ct_form_drafts` row per user/model/action/record; stages uploaded files as ActiveStorage blobs |
| Routes | `config/routes.rb` | 2 JSON endpoints for autosave/clear |
| Controller | `app/controllers/concerns/cm_admin/progressive_form_helper.rb` | Autosave/clear endpoints |
| Services | `app/services/cm_admin/actions/{progressive_form_helpers,new,edit,create,update,base}.rb` | Navigation, validation scoping, final save |
| Views + JS | `lib/cm_admin/view_helpers/form_helper.rb`, `app/views/cm_admin/main/*`, `app/assets/javascripts/cm_admin/controllers/{save_draft,jump_to_step,discard_form}_controller.js` | Stepper UI, autosave, discard |

---

## 1. DSL declaration

`step(name, &)` is defined in `lib/cm_admin/models/dsl_method.rb` and is only legal
inside `cm_new` / `cm_edit` (any other use raises at boot):

```ruby
def step(name, &)
  raise 'Step blocks can be used only with new or edit actions' unless %w[new edit].include?(@current_action&.name)

  @current_action.steps ||= []
  current_step = CmAdmin::Models::Step.new(name, current_action: @current_action, cm_model: self)
  @current_action.steps << current_step
  previous_step = @current_step
  @current_step = current_step
  instance_eval(&)
  @current_step = previous_step
end
```

The key trick: a `@current_step` instance variable is set while the block evaluates, so
any `cm_section` / `row` declared inside lands on that step's `entities` instead of the
flat `available_fields` list (both `cm_section` and `row` check `@current_step` first).

`CmAdmin::Models::Step` (`lib/cm_admin/models/step.rb`) is a thin container:

- `field_names` — flattens every `Section#section_fields` / nested `Row` into the
  field symbols on the step.
- `field_for_error?(attribute)` — matches a validation error attribute against a field
  name, its `_id` foreign key, and its singularized `_ids` collection, e.g. error
  `:user` matches field `:user_id`, error `:tag` matches `:tag_ids`. This is what makes
  association errors land on the right step.

`CmAdmin::Models::Action` gains `steps` (default `[]`), the `progressive?` predicate
(`steps.present?`) and `clamp_step_index` (keeps a requested index in `0...steps.length`,
falling back to `0`).

---

## 2. Draft state (DB-backed)

Everything is stored in a `CtFormDraft` row scoped per
**user + model + action + record-id** (so `new` and `edit` of the same model, and
different records, never collide). The table is created by the
`cm_admin:form_draft` generator:

| Column | Contents |
| --- | --- |
| `owner` (polymorphic) | The signed-in user |
| `ar_model_name` / `ar_action_name` | e.g. `DemoForm` / `new` |
| `record_id` | `new` or the record id (string) |
| `data` (jsonb) | Merged draft attributes (string keys) |
| `step_index` | Current step index (nil for non-step forms) |
| `error_report` (jsonb) | Serialized validation errors pending re-display on a step |
| `attachments` (jsonb) | Field name → staged ActiveStorage blob id(s), e.g. `{ "image" => 12, "documents" => [13, 14] }` |
| `saved_at` | Autosave timestamp for the "Autosaved X ago" label |

There is a unique index on `(owner, ar_model_name, ar_action_name, record_id)`, and the
helpers save with a `RecordNotUnique` retry so two concurrent autosaves of the same
context can't create duplicate rows.

Notes:

- The step index lives **only** here. The form URL has no `?step=` query param.
- Draft attributes are merged across steps: each POST merges its params into the stored
  `data` hash (`progressive_form_attributes`), so earlier steps' values survive.
- The row is created lazily on the first draft write (autosave, step navigation, or a
  final submit) and destroyed when the form is submitted successfully or discarded —
  a plain GET never writes a draft row.
- **Uploaded files are staged on the draft** (see §3f): a file selected in any step is
  uploaded to ActiveStorage and its blob id kept in `attachments`, so it survives the
  step round trip and is transferred to the record on the final submit.

---

## 3. Request lifecycle

### 3a. First visit — GET `new` / `edit`

`Actions::New` / `Actions::Edit` call `prepare_progressive_form` first:

```ruby
def prepare_progressive_form
  return unless progressive_form?

  clear_progressive_state if saved_progressive_step_index.blank?
end
```

- If there is **no** saved step index, any stale draft is wiped — a fresh visit starts clean.
- If a draft exists (e.g. you navigated away mid-wizard and came back), the record is
  hydrated from it:
  - `New`: `ar_model.new(progressive_form_state)` — record is rebuilt from the draft.
  - `Edit`: `ar_object.assign_attributes(progressive_form_state)` — draft overrides the
    persisted record (only in memory; nothing is saved).
- `restore_progressive_errors` re-attaches any stored errors that belong to the step
  being rendered (see §5).

The view layer picks the step to render:
`progressive_current_step_index` → `action.clamp_step_index(progressive_draft_for&.step_index)`.
`generate_form` then renders **only** that step's entities
(`form_with_mentioned_fields(..., progressive: true)`).

### 3b. Autosave — JS → `POST /cm_admin/cm_api/save_progressive_form`

Handled by `save_draft_controller.js` (attached to `.form-page`, drives the form marked
`data-autosave-form` — drawer/modal forms opt out):

- Any `input`/`change` marks the form dirty and restarts a **10 s inactivity timer**
  (`AUTOSAVE_INACTIVITY_MS`); when it fires, `sendSave()` POSTs the whole form.
- `turbo:before-visit` triggers `saveOnLeave` — a `keepalive: true` fetch so navigating
  away doesn't lose edits.
- The payload is `FormData` + `step` (from the hidden field) + `model_name` /
  `action_name` / `record_id` (from `data-autosave-*`). Password fields and `_method`
  are stripped; only string values are sent.

Server side, the concern `save_progressive_form` does two things:

1. **Updates the step index**, with a race-safe rule:

```ruby
if params[:target_step].present?
  # Explicit jumps (jump_to_step / error links) may move backwards.
  actions_service.save_progressive_step_index([params[:target_step].to_i, 0].max)
elsif params[:step].present?
  # Autosave requests can arrive stale (e.g. an in-flight saveOnLeave from the
  # previous step) and must not regress the draft step.
  index = [params[:step].to_i, 0].max
  saved = actions_service.saved_progressive_step_index
  actions_service.save_progressive_step_index(index) if saved.blank? || index >= saved
end
```

2. **Merges attributes into the draft**: `progressive_form_attributes(params.slice(:step, model_key))`
   merges into the draft row's `data` and stamps `saved_at`. The controller responds
   `head :ok`; the JS updates the "Autosaved just now" label.

### 3c. Next / Back — step POST → `progressive_form_responder`

Clicking Next/Back submits the form (with a hidden `step` field). Both `cm_create` and
`cm_update` detect a progressive form from the service result and delegate to
`progressive_form_responder` instead of the normal `resource_responder`:

```ruby
def progressive_form_responder(form_params)
  resource_identifier                                  # (1) Pundit authorize
  return if controller.performed?

  step_index = form_params[:step].to_i
  if form_params[:wizard_action_back].present?         # (2) Back
    save_progressive_step_index([step_index - 1, 0].max)
    return controller.redirect_to(progressive_form_path)
  end

  unless step_valid?(step_index)                       # (3) validate current step
    store_progressive_errors
    flash.now[:alert] = 'Please correct the errors before continuing'
    controller.render(progressive_form_view, status: :unprocessable_entity)
    return
  end

  return advance_to_next_step(step_index) unless last_progressive_step?(step_index)  # (4)

  resource_responder                                   # (5) final step: real save
  clear_progressive_state if ar_object.errors.empty?
end
```

1. **Authorize** — Pundit `authorize` runs on *every* step POST, not just the last one.
2. **Back** — never re-validates; just saves the previous index (min 0) and redirects.
3. **Next on an invalid step** — renders the same step with `422` and stores the errors
   for re-display.
4. **Next on a valid non-final step** — `advance_to_next_step` stores errors (empty on
   success), saves `index + 1`, redirects to the plain form path. The redirect is what
   re-renders with the new step.
5. **Final step** — falls through to the normal `resource_responder` (save + flash +
   redirect). On success, the draft is destroyed.

Because `Create`/`Update` services build the record from the *draft* (not just the POST
params), the final save sees every value from every step:

- `Create#call`: `progressive_form_params(params)` → `Model.new(progressive_form_state)`
  then `assign_attributes(progressive_form_attributes(params))` and
  `restore_attachments(record)` (re-attaches staged files).
- `Update#call`: loads the record and `assign_attributes(progressive_form_attributes(params))`
  (which merges into the draft), then `restore_attachments(ar_object)`.

### 3d. Jumping to a step — stepper / error links

`jump_to_step_controller.js` backs every clickable step link (stepper labels with
errors, and `progressive_error_step_link` in the alerts partial). It:

1. POSTs `target_step` (+ model/action/record id) to `save_progressive_form` — the
   `target_step` branch lets it move **backwards**, unlike autosave.
2. `Turbo.visit`s the plain form URL. The GET re-renders from the draft at the new
   step index.

### 3e. Discard

`discard_form_controller.js` on the toolbar's Discard button:

1. Opens the shared Bootstrap `#discardConfirmModal` (native `confirm()` is gone).
2. On confirm: resets the form, dispatches `cm:form:discard` (tells the autosave
   controller to stop saving and to wait for in-flight saves via the `cm:form:autosave-idle`
   event), then `DELETE`s `clear_progressive_form`.
3. `clear_progressive_form` destroys the draft row — and purges any staged files (an
   abandoned draft's blobs are only referenced by the draft, so they are deleted too).
4. Navigates to the form URL (fresh state) → `referrer` field → configured default →
   `window.history.back()`.

The same discard flow is shared by **all** forms — progressive or not — and normal
(non-step) forms also get draft persistence and the toolbar via the same machinery
(they just never store a step index).

### 3f. Attachments survive the steps

Uploaded files can't be JSON-serialized into the draft `data`, so they are **staged**:

1. On any step POST (`Next` / `Back` / final submit), `progressive_form_attributes`
   partitions `ActionDispatch::Http::UploadedFile` values out of the scalar params and
   calls `CtFormDraft#stage_files!` for them.
2. Each file is uploaded to ActiveStorage as a blob, attached to the draft's
   `files` association, and its **blob id** recorded in the `attachments` jsonb
   (field name → id, or array of ids for `has_many_attached`).
3. When a step renders or the final submit builds the record, `restore_attachments`
   re-attaches the staged blobs to the in-memory record through the ActiveStorage
   **setters** — so hydration only sets pending `attachment_changes` and never writes
   to the DB before the final save.
4. Re-staging a field purges the previous staged blob (it can't be referenced anywhere
   else). On a successful final save the record owns the blobs and the draft is simply
   destroyed; on discard the blobs are purged.

```ruby
# stage: UploadedFile → blob on the draft
draft.stage_files!('image' => uploaded_file, 'documents' => [f1, f2])

# restore: pending changes on the record, applied when the record is saved
draft.restore_attachments(record)
# record.image = blob            # has_one — replaces on save
# record.documents = existing + blobs  # has_many — union on save
```

Note: file *removals* of previously persisted attachments (`attachment_destroy_ids`)
are still applied only on the final submit.

---

## 4. Validation scoping

`step_valid?(step_index)` runs full-record validation but keeps **only** errors that
map to the current step:

```ruby
def step_valid?(step_index)
  ar_object.valid?
  step = current_action.steps[step_index]
  attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step.field_for_error?(attr) }
  attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
  ar_object.errors.empty?
end
```

Consequence: a required field in step 5 cannot block advancing past step 1. The record
is validated as a whole (so cross-field validators still run), but only the current
step's errors decide "can I continue?"

---

## 5. Error routing across steps

When a step POST fails, `store_progressive_errors` serializes `errors.messages` into
the draft's `error_report` column. When a step renders, `restore_progressive_errors`
redistributes them:

```ruby
stored.each do |attribute, messages|
  owner = current_action.steps.index { |step| step.field_for_error?(attribute) }
  if owner.nil? || owner == step_index
    Array(messages).each { |message| record.errors.add(attribute, message) }
  else
    remaining[attribute] = messages          # keep for the step it belongs to
  end
end
draft.error_report = remaining
```

- Errors for the **current** step are re-attached to the record (shown inline).
- Errors for **other** steps stay in the draft, so when the user eventually navigates
  there they appear too.
- In the alerts partial, `progressive_error_step_link` renders each error as a link
  that jumps to its owning step (via `jump_to_step`).

---

## 6. View layer

`lib/cm_admin/view_helpers/form_helper.rb`:

- **Stepper** (`progressive_stepper`) — an `<ol>` of steps with statuses
  `active` / `error` / `completed` / `upcoming`; completed steps show a check, error
  steps an exclamation, upcoming steps their number. `visible_progressive_step_indexes`
  implements a **sliding window** (`STEPPER_COLLAPSE_THRESHOLD = 4`): when there are
  more than 4 steps, a window of 3 around the current step plus the last step is shown,
  collapsed intermediates render as an ellipsis, and the last step's label is shown
  only when it's active.
- **Error links** — `progressive_step_index_for`, `progressive_step_has_errors?`,
  `progressive_jump_step_data` wire error attributes back to clickable steps.
- **Footer** (`_form_submit_buttons.html.slim`) — hidden `step` field, `Back`
  (when index > 0), and Next / final-submit (check icon) button. Normal forms keep
  their submit + split dropdown.
- **Toolbar** — `cm_discard_button`, `cm_form_saved_at`, `cm_relative_time_from`
  render the "Autosaved X ago" text + Save Draft + Discard on every form page.

---

## 7. Key files

| File | Responsibility |
| --- | --- |
| `lib/cm_admin/models/dsl_method.rb` | `step` DSL method (sets `@current_step`) |
| `lib/cm_admin/models/step.rb` | `Step` model: `field_names`, `field_for_error?` |
| `lib/cm_admin/models/action.rb` | `steps`, `progressive?`, `clamp_step_index` |
| `config/routes.rb` | `save_progressive_form` / `clear_progressive_form` routes |
| `app/models/ct_form_draft.rb` | Draft store: `stage_files!`, `restore_attachments`, `purge_and_destroy` |
| `lib/generators/cm_admin/form_draft_generator.rb` | `rails generate cm_admin:form_draft` migration |
| `app/controllers/concerns/cm_admin/progressive_form_helper.rb` | Autosave/clear endpoints (`save`/`clear`) |
| `app/services/cm_admin/actions/progressive_form_helpers.rb` | Draft merge, step index, `step_valid?`, responder, error storage |
| `app/services/cm_admin/actions/{new,edit,create,update}.rb` | Hydrate from draft / restore attachments / dispatch to responder |
| `app/services/cm_admin/actions/base.rb` | `resource_responder` (final save), includes the helpers module |
| `app/controllers/cm_admin/resource_controller.rb` | `cm_create`/`cm_update` route to `progressive_form_responder` |
| `lib/cm_admin/view_helpers/form_helper.rb` | Stepper, toolbar helpers (`progressive_draft_for`, `cm_form_saved_at`), per-step form rendering |
| `app/views/cm_admin/main/_form_submit_buttons.html.slim` | Back/Next/final footer |
| `app/views/layouts/_discard_confirm_modal.html.slim` | Shared discard modal |
| `app/assets/javascripts/cm_admin/controllers/save_draft_controller.js` | Inactivity autosave, save-on-leave, discard handshake, save-state label |
| `app/assets/javascripts/cm_admin/controllers/jump_to_step_controller.js` | Teleport to a step via `target_step` |
| `app/assets/javascripts/cm_admin/controllers/discard_form_controller.js` | Modal → reset → clear draft → navigate |
| `feature-app/app/models/concerns/cm_admin/demo_form.rb` | Reference implementation: 7-step `new`, 7-step `edit` |

---

## 8. Design decisions worth knowing

- **Step index in the draft, not the URL** — survives refresh, and means a shared /
  bookmarked URL can't land a user on a step they haven't reached. Cost: two JSON
  endpoints to move state around.
- **Draft merge, not per-step persistence** — the target record's table is untouched
  until the final submit; `new` never even creates a row. `edit` only loads + assigns
  in memory.
- **DB-backed, not session** — the draft lives in `ct_form_drafts`, so drafts can grow
  far beyond the 4 KB session cookie limit (a large step previously raised
  `ActionDispatch::Cookies::CookieOverflow`) and survive server restarts.
- **`target_step` vs `step`** — the distinction exists purely to handle the race where
  a `keepalive` autosave from the *previous* step lands after you've already advanced;
  autosave may only move forward or hold, explicit jumps may go anywhere.
- **Files are staged, not dropped** — uploaded files are uploaded to ActiveStorage and
  referenced by blob id on the draft, so they survive stepping back/forward and are
  transferred to the record on the final submit. Staged blobs are purged on discard or
  when replaced.
- **Validation runs on the whole record** but only the current step's errors are
  blocking — keeps the wizard linear without breaking cross-field validators.
