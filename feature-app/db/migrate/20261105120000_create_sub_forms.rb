class CreateSubForms < ActiveRecord::Migration[8.0]
  def change
    create_table :sub_forms do |t|
      t.string :name
      t.integer :position
      t.references :demo_form, null: false, foreign_key: true

      t.timestamps
    end
  end
end
