class CreateFileExports < ActiveRecord::Migration[8.0]
  def change
    create_table :file_exports do |t|
      t.string :associated_model_name
      t.integer :associated_model_id
      t.references :exported_by, polymorphic: true, null: false
      t.datetime :expires_at
      t.integer :status, default: 0
      t.jsonb :params, default: {}
      t.integer :export_type, default: 0
      t.string :url
      t.string :action_name
      t.datetime :completed_at
      t.jsonb :error_report, default: {}

      t.timestamps
    end
  end
end
