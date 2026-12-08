class CreateCtWorkflowEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :ct_workflow_events do |t|
      t.uuid :uuid, null: false
      t.string :event_type, null: false
      t.string :record_type, null: false
      t.string :record_id, null: false
      t.jsonb :field_changes, null: false, default: {}
      t.string :actor_type
      t.string :actor_id
      t.integer :status, null: false, default: 0
      t.integer :attempts, null: false, default: 0
      t.datetime :locked_at
      t.datetime :processed_at
      t.text :error_message
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.index :uuid, unique: true
      t.index [:status, :created_at]
      t.index [:record_type, :record_id, :created_at], name: "index_ct_workflow_events_on_record"

      t.timestamps
    end
  end
end
