class CreateSubForms < ActiveRecord::Migration[8.1]
  def change
    create_table :sub_forms do |t|
      t.string :name
      t.integer :position
      t.references :demo_form, null: false, foreign_key: true, index: false

      t.timestamps

      t.index %i[demo_form_id position]
    end
  end
end
