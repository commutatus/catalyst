---
title: State Machines
sidebar_label: 🔀 State Machines
description: Declare a record's states and transitions once on the model with state_machine, and get the admin actions, bulk actions and filter for free.
sidebar_position: 7
---

# State Machines

`state_machine` declares, in one place on the model, which state changes a record allows and how the admin offers them. Each `transition` line is both the rule and the button. Catalyst builds an action for it on every row and show page, and only shows that action when the record can make the move.

The state lives in an ordinary column (a string or an `enum`), so it filters, sorts and exports like any other column. A model can have one machine per column, such as `status` and `payment_state`.

## Quick example

Declare the machine inside the model's `catalyst` block:

```ruby
module Catalyst
  module Admin::ExpenseClaim
    extend ActiveSupport::Concern

    included do
      catalyst do
        state_machine :status, initial: :draft do
          transition :submitted, from: :draft, display_name: "Submit", allow_bulk: true
          transition :approved, from: :submitted, display_name: "Approve", allow_bulk: true
          transition :rejected, from: :submitted, display_name: "Reject" do
            form_field :rejection_comment, input_type: :text, is_required: true
          end
          transition :draft, from: :submitted, display_name: "Request changes"
          transition :reimbursed, from: :approved, display_name: "Mark reimbursed"
        end

        index do
          column :status, field_type: :badge, badge_class: { approved: "ct-badge-green", rejected: "ct-badge-red" }
        end
      end
    end
  end
end
```

There is nothing to include. The `state_machine` lines are read as soon as the model calls `catalyst`, so the rules exist wherever the model is used, including migrations, seeds and other tasks where the rest of the `catalyst` block doesn't run. The same call also works in the model itself, before or after the column's `enum`.

:::note
If your app also uses the `state_machines` gem, which owns `state_machine` too, declare Catalyst's machines inside `catalyst do`, or add `include Catalyst::StateMachine` to the model first.
:::

This gives you:

- A modal action for every transition, offered only when the record can make that move. With a block, the modal asks for the fields in it and saves them with the new state.
- A bulk action for each transition marked `allow_bulk: true`. Records that can't make the move fail on their own row, and the rest still run.
- A multi-select filter on the state column, which you don't have to declare.

The state column is an ordinary column, so show it as a badge the usual way, with `field_type: :badge` and `badge_class` (see [Status badges](../fields/status-badges.md)).

The rules also apply outside the admin. A plain `update(status: "reimbursed")` from `draft` fails validation with "Status can't change from draft to reimbursed", whether it comes from a form, the console, a job or an API.

## `state_machine`

```ruby
state_machine(column = :status, initial: nil, background: false, &block)
```

| Name            | Type      | Default   | Description                                                      |
| --------------- | --------- | --------- | ---------------------------------------------------------------- |
| `column`        | `Symbol`  | `:status` | The column that holds the state: a `string` column or an `enum`. |
| `initial`       | `Symbol`  | `nil`     | State given to new records when the column is blank.             |
| `background`    | `Boolean` | `false`   | `true` keeps the rules but adds nothing to the admin, for states only your code sets. |

Declaring a machine again for the same column, in the model or a subclass, replaces it: repeat every transition you
want to keep. A state whose predicate the model already has, such as `valid` or `changed`, raises an
`ArgumentError` on a string column, as `valid?` couldn't answer for both.

Put `state_machine` at the top of the `catalyst` block, or in the model body. The model reads its machines early,
before the rest of the block runs, so the rules exist in migrations and seeds; a line above that raises in that early
pass (one that needs the full DSL, such as `nil.map` in a filter option) stops it before the machine is read.

If another gem, such as [state_machines](https://github.com/state-machines/state_machines), also defines
`state_machine`, its version is used. Add `include Catalyst::StateMachine` to a model to use Catalyst's there.
Both libraries keep their machines under a `state_machines` accessor, so don't declare machines from both on
one model.

### `transition`

```ruby
transition(to, from:, **options, &form_block)
```

Allows moving to `to` from each state in `from` (a symbol or an array), and adds the admin action for it:

| Option                | Type      | Default                   | Description                                                                                               |
| --------------------- | --------- | ------------------------- | --------------------------------------------------------------------------------------------------------- |
| `display_name`        | `String`  | `<to, titleized>`         | Button label, modal title and confirmation text. Bulk actions use `"Bulk Transition: …"`. A machine with more than one transition groups its buttons in a `"Transition: <column>"` dropdown (e.g. `Transition: Status`). A transition without a form gets a default confirmation text, `"You're moving this expense claim to Submitted."`; set `modal_configuration: {description: …}` to replace it. |
| `action_name`         | `Symbol`  | `<column>_to_<to>`        | Name of the action, which role permissions are granted against; the bulk action is `bulk_<action_name>`. See [Renaming a state](#renaming-a-state). |
| `method`             | `Symbol`  | `nil`                     | Model method to run instead of `transition_to!`. See [Running your own method](#running-your-own-method). |
| `guard`              | `Symbol`/`Proc` | `nil`              | Condition the record must meet for the move: a method name or a lambda receiving the record. Checked when offering the action, and for `transition_to!` and direct updates. |
| `allow_bulk`          | `Boolean` | `false`                   | Also add a bulk action.                                                                                   |
| `display_if`          | `Proc`    | `nil`                     | Extra condition for showing and running the action, checked for each record of a bulk action too.         |
| `icon_name`           | `String`  | `fa-solid fa-arrow-right` | Font Awesome icon class.                                                                                  |
| `icon_style`          | `String`  | `nil`                     | Inline icon style.                                                                                        |
| `modal_configuration` | `Hash`    | `{}`                      | Overrides the modal's `title`, `description` or `confirmation_text`.                                      |
| `success_message`     | `Proc`    | "… moved to …"            | Receives the record; returns `{ header:, body:, icon: }`.                                                 |
| `background`          | `Boolean` | `false`                   | `true` keeps the rule but adds no action, for moves only your code makes (a job, a webhook).            |

The block takes the same `form_field` calls as a [form](../fields/form-fields.md).

A field marked `is_required: true` is required by the model for that move, from every caller, not only the admin
modal: `transition_to!` and a plain `update` refuse it while the field is blank, with the usual "can't be blank"
error, and `transition_to!` does so before any callback runs. Pass the value with the move, as a GraphQL mutation
would:

```ruby
transition :submitted, from: :draft do
  form_field :submitted_at, input_type: :date, is_required: true
end

claim.transition_to!(:submitted)                            # raises: Submitted at can't be blank
claim.transition_to!(:submitted, submitted_at: Date.current) # moves
```

If the model already validates the field's presence, that validation reports it, so the error isn't shown twice.

A failed transition reports `"<Model> couldn't be moved to <state>"` with the record's errors; the message is not configurable.

A target state reached from several states is one action. Pass an array (`from: %i[submitted approved]`), or repeat `transition` with the same target, in which case the options are merged.

The actions are named `<column>_to_<state>` (`status_to_approved`) and the bulk actions `bulk_<column>_to_<state>`. Grant them to roles on the permissions screen like any other action.

### Other methods in the block

| Method                                                                          | What it does                                                                                                  |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| `before_transition(method = nil, from: [], to: [], &block)`                     | Runs once the move is allowed and passes its guard, before the state is saved, inside the transaction. Raise to stop the transition. |
| `after_transition(method = nil, from: [], to: [], after_commit: false, &block)` | Runs after the state is saved. `after_commit: true` waits until the transaction commits, for emails and jobs. |

Callbacks run on the record, and a block receives `from` and `to`. An empty `from:` or `to:` matches any state:

```ruby
after_transition to: :approved, after_commit: true do |from, _to|
  ExpenseMailer.approved(self, previous_state: from).deliver_later
end
```

## What a record gets

| Method                                    | What it does                                                                                                                                                                                        |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `transition_to!(state, on: nil, **attrs)` | Saves the new state and `attrs` in one transaction and runs the callbacks. Raises `ActiveRecord::RecordInvalid` if the move isn't allowed or validation fails, and puts back the attributes it set. |
| `transition_to(state, on: nil, **attrs)`  | Same, but returns `false` instead of raising.                                                                                                                                                       |
| `can_transition_to?(state, on: nil)`      | Whether the move is allowed from the current state and passes its `guard`.                                                                                                     |
| `allowed_transitions(on: nil)`            | The states the record can move to from its current state.                                                                                                                                           |
| `draft?`, `submitted?`, …                 | A predicate per state for string columns. Enums already have them.                                                                                                                                  |
| `state_transitions`                       | Every logged move of the record, as `Catalyst::StateTransition` rows. See [Transition log](#transition-log).                                                                                        |
| `transitioned_at(state, on: nil)`         | When the record last entered `state`, or `nil`. Needs the transition log.                                                                                                                           |
| `transitioned_by(state, on: nil)`         | Who moved the record into `state` last time, or `nil`. Needs the transition log.                                                                                                                    |

`on:` picks the machine, and defaults to the model's first one. Only `transition_to!` and `transition_to` run the callbacks. A plain `update` is checked against the rules but runs none.

Moves are checked from the saved state, so an unsaved change to the column doesn't change what `allowed_transitions`
returns or which callbacks run.

The rules apply to changes, not to creating a record: a new record can start in any state the machine knows, which
seeds, imports and factories rely on. To make every record start in the initial state, validate it on create:

```ruby
validates :status, inclusion: {in: %w[draft]}, on: :create
```

## Recipes

### Running your own method

Use `method:` when the transition does more than change the state, such as sending an email. The method should call `transition_to!` itself. A transition without form fields calls it with no arguments; one with form fields passes them as keyword arguments, named after the fields:

| Method signature                 | Called as                                 |
| -------------------------------- | ----------------------------------------- |
| `def submit`                     | `submit`                                  |
| `def reject(rejection_comment:)` | `reject(rejection_comment: "No receipt")` |

A transition with form fields whose method doesn't take keyword arguments raises an `ArgumentError` when the admin loads, and a keyword that doesn't match a field raises when the form is submitted, so renaming or reordering fields can't silently pass the wrong value.

```ruby
transition :rejected, from: :submitted, method: :reject do
  form_field :rejection_comment, input_type: :text, is_required: true
end

def reject(rejection_comment:)
  transition_to!(:rejected, rejection_comment:)
  ExpenseMailer.rejected(self).deliver_later
end
```

Every field in the transition's block is passed, with `nil` for one left blank, so the model's validations report missing values.

Moving side effects into an `after_transition` callback often removes the need for `method:`, and it also covers transitions made outside the admin.

### Two machines on one model

```ruby
enum :payment_state, { unpaid: 0, scheduled: 1, paid: 2 }

state_machine :status, initial: :draft do
  transition :submitted, from: :draft
  transition :approved, from: :submitted
end

state_machine :payment_state, initial: :unpaid do
  transition :scheduled, from: :unpaid
  transition :paid, from: :scheduled
end
```

Each machine gets its own actions and filter. From code, pick the machine with `on:`: `claim.transition_to!(:paid, on: :payment_state)`.

### Rules that depend on other fields

A transition says which moves exist. A rule that depends on other data is a `guard:` — a method name or a lambda receiving the record. The action is offered, and the move allowed, only while the guard passes:

```ruby
transition :approved, from: :submitted, guard: :under_approval_cap?

def under_approval_cap? = amount <= 50_000
```

A lambda works too: `guard: ->(claim) { claim.amount <= 50_000 }`. While the guard fails, `transition_to!` and direct updates are blocked with "… can't change to approved under the current conditions".

For "above the cap, require additional approval", route high values to an intermediate state that a second approver clears. Guards apply per source state, so the second step needs none:

```ruby
transition :pending_approval, from: :submitted, guard: ->(claim) { claim.amount > 50_000 }
transition :approved, from: :pending_approval
transition :approved, from: :submitted, guard: ->(claim) { claim.amount <= 50_000 }
```

When the rule needs a custom error message, keep it in a validation instead — it also covers saves outside the admin:

```ruby
validate :payment_scheduled_only_when_approved

def payment_scheduled_only_when_approved
  return unless will_save_change_to_payment_state? && scheduled? && !approved?

  errors.add(:payment_state, "can be scheduled only for approved claims")
end
```

A `guard:` hides the button itself when it would fail; with a validation, add a matching `display_if:` instead.

### Background transitions

Mark moves that only your code makes, such as a job or a webhook, with `background: true`. The rule still applies, but the admin offers no action for it. It works on one transition or on the whole machine:

```ruby
state_machine :sync_state, initial: :pending, background: true do
  transition :synced, from: :pending
end

state_machine :status, initial: :draft do
  transition :ai_processing, from: :draft, background: true
end
```

### Renaming a state

Each transition's action is named after the column and the target state (`status_to_approved`, `bulk_status_to_approved`), and role permissions are granted against those names. Renaming the state or the column renames the action, so roles lose it without an error: the button disappears for them.

Keep the old name with `action_name:`, so the permission still applies:

```ruby
transition :accepted, from: :submitted, display_name: "Accept", action_name: :status_to_approved
```

Or rename the permissions in the same deploy, with a data migration that updates `Catalyst::Permission` rows from the old action names to the new ones.

### Transition log

Run the generator once to log every state change of every machine in the app:

```bash
rails generate catalyst:add_state_transitions
rails db:migrate
```

Each saved change to a state column then adds a row to `ct_state_transitions`:

| Column            | Holds                                                                                          |
| ----------------- | ---------------------------------------------------------------------------------------------- |
| `transitionable`  | The record that moved (polymorphic)                                                            |
| `transitioned_by` | `Current.user` at the time, or `nil` in jobs, the console and seeds (polymorphic)              |
| `state_column`    | The machine's column, e.g. `status`                                                            |
| `from_state`      | The state before; `nil` for the row written when the record is created                          |
| `to_state`        | The new state                                                                                  |
| `metadata`        | The values passed to `transition_to!` with the move (an admin action's form fields), minus blanks and uploads |
| `created_at`      | When the change happened                                                                       |

```ruby
claim.transitioned_at(:submitted)  # => last time it was submitted
claim.transitioned_by(:submitted)  # => the user who did it
claim.state_transitions.on_column(:status).chronological  # => every move, in order
```

- Rows are only ever added. A state entered twice gets two rows, so resubmissions stay visible.
- Plain `update` and `save` calls that change the column are logged too, with empty `metadata`. A save that leaves the state alone adds nothing.
- The row is written in the save's transaction, so a move that rolls back leaves no row.
- Deleting a record keeps its rows. Without the table, nothing is logged and `transitioned_at` returns `nil`.

### Testing transitions

The [testing helpers](../getting-started/testing.md) run the generated actions like any custom or bulk action:

```ruby
expect(catalyst_run(claim, :status_to_rejected, params: { rejection_comment: "No receipt" })).to succeed
expect(catalyst_run_bulk(ExpenseClaim, :bulk_status_to_submitted, [claim])).to succeed
expect(catalyst_offered_actions(claim)).to include("status_to_submitted")
```

## Related

- [Custom actions](./custom-actions.md)
- [Bulk actions](./bulk-actions.md)
- [Record history](../features/record-history.md): keep a log of every state change
