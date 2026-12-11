class CreateCtScheduledQueries < ActiveRecord::Migration[8.0]
  def change
    create_table :ct_scheduled_queries do |t|
      t.string :name, null: false
      t.jsonb :steps, null: false, default: []
      t.string :cron_string, null: false
      t.integer :status, default: 0, null: false
      t.text :workflow
      t.datetime :last_run_at

      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end
  end
end
