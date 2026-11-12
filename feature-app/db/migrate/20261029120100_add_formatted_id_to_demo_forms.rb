class AddFormattedIdToDemoForms < ActiveRecord::Migration[8.1]
  def change
    add_column :demo_forms, :formatted_id, :string
  end
end
