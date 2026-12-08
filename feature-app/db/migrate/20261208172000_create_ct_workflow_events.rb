class CreateCtWorkflowEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :ct_workflow_events do |t|
      t.uuid :uuid, null: false
      t.string :event_type, null: false
      t.string :model_name, null: false
      t.string :record_id, null: false
      t.jsonb :changes, null: false, default: {}
      t.string :actor_type
      t.string :actor_id
      t.integer :status, null: false, default: 0
      t.integer :attempts, null: false, default: 0
      t.datetime :locked_at
      t.datetime :processed_at
      t.text :error_message
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end

    add_index :ct_workflow_events, :uuid, unique: true
    add_index :ct_workflow_events, [:status, :created_at]
    add_index :ct_workflow_events, [:model_name, :record_id, :created_at], name: "index_ct_workflow_events_on_record"
  end
end
