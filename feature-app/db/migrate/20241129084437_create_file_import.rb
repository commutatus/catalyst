class CreateFileImport < ActiveRecord::Migration[8.0]
  def change
    create_table :file_imports do |t|
      t.string :associated_model_name
      t.integer :associated_model_id
      t.references :added_by, polymorphic: true, null: false
      t.jsonb :error_report
      t.datetime :completed_at
      t.integer :status, default: 3, null: false

      t.timestamps
    end
  end
end
