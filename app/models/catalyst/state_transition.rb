# One row per saved state change of a Catalyst::StateMachine column. Rows are only ever added: created_at is
# the time of the change.
class Catalyst::StateTransition < ApplicationRecord
  self.table_name = "ct_state_transitions"

  belongs_to :transitionable, polymorphic: true
  belongs_to :transitioned_by, polymorphic: true, optional: true

  scope :on_column, ->(column) { where(state_column: column.to_s) }
  scope :chronological, -> { order(:created_at, :id) }
end
