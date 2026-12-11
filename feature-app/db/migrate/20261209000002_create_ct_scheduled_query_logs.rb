class CreateCtScheduledQueryLogs < ActiveRecord::Migration[8.0]
  def change
    create_table :ct_scheduled_query_logs do |t|
      t.references :scheduled_query, null: false, foreign_key: {to_table: :ct_scheduled_queries}
      t.integer :status, default: 0, null: false
      t.datetime :started_at
      t.datetime :completed_at
      t.text :execution_log

      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end
  end
end
