class CreateManagedColumns < ActiveRecord::Migration[7.0]
  def change
    create_table :managed_columns do |t|
      t.integer :user_id
      t.string :table_name
      t.string :associated_table_name
      t.string :enabled_columns, array: true, default: []
      t.string :hidden_columns, array: true, default: []
      t.integer :records_per_page, default: 20

      t.timestamps
    end
  end
end
