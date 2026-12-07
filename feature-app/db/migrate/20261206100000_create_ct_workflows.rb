class CreateCtWorkflows < ActiveRecord::Migration[8.1]
  def change
    create_table :ct_workflows do |t|
      t.string :name, null: false
      t.text :description
      t.bigint :owner_id, null: false
      t.integer :status, null: false, default: 0
      t.bigint :current_version_id
      t.string :trigger_type, null: false, default: "schedule"
      t.string :cron_string, null: false
      t.string :time_zone, null: false, default: "UTC"
      t.datetime :next_run_at
      t.datetime :last_run_at
      t.integer :failure_streak, null: false, default: 0
      t.string :created_via, null: false, default: "admin"
      t.bigint :inbox_conversation_id
      t.timestamps
    end
    add_index :ct_workflows, :owner_id
    add_index :ct_workflows, [:status, :next_run_at]

    create_table :ct_workflow_versions do |t|
      t.references :workflow, null: false, foreign_key: {to_table: :ct_workflows}
      t.integer :number, null: false
      t.jsonb :definition, null: false, default: {}
      t.bigint :created_by_id
      t.datetime :created_at, null: false
    end
    add_index :ct_workflow_versions, [:workflow_id, :number], unique: true

    create_table :ct_workflow_runs do |t|
      t.references :workflow, null: false, foreign_key: {to_table: :ct_workflows}
      t.references :workflow_version, null: false, foreign_key: {to_table: :ct_workflow_versions}
      t.datetime :scheduled_for, null: false
      t.string :trigger, null: false, default: "schedule"
      t.integer :state, null: false, default: 0
      t.bigint :triggered_by_id
      t.datetime :started_at
      t.datetime :completed_at
      t.text :output_summary
      t.text :error_message
      t.timestamps
    end
    add_index :ct_workflow_runs, [:workflow_id, :scheduled_for], unique: true
    add_index :ct_workflow_runs, :state

    create_table :ct_workflow_step_runs do |t|
      t.references :workflow_run, null: false, foreign_key: {to_table: :ct_workflow_runs}
      t.integer :position, null: false
      t.string :kind, null: false
      t.integer :state, null: false, default: 0
      t.jsonb :output, null: false, default: {}
      t.text :error_message
      t.datetime :started_at
      t.datetime :completed_at
      t.timestamps
    end
    add_index :ct_workflow_step_runs, [:workflow_run_id, :position], unique: true
  end
end
