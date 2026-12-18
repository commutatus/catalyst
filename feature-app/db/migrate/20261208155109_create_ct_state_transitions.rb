class CreateCtStateTransitions < ActiveRecord::Migration[8.1]
  def change
    create_table :ct_state_transitions do |t|
      t.references :transitionable, polymorphic: true, null: false
      t.references :transitioned_by, polymorphic: true
      t.string :state_column, null: false
      t.string :from_state
      t.string :to_state, null: false
      t.jsonb :metadata, null: false, default: {}
      t.datetime :created_at, null: false
    end
  end
end
