class CreateCtExtensions < ActiveRecord::Migration[8.1]
  def change
    create_table :ct_extensions do |t|
      t.string :kind, null: false
      t.string :target_model, null: false
      t.string :key, null: false
      t.string :label, null: false
      t.jsonb :settings, null: false, default: {}
      t.integer :position, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.references :created_by
      t.references :updated_by

      t.timestamps
    end
    add_index :ct_extensions, %i[target_model key], unique: true
  end
end
