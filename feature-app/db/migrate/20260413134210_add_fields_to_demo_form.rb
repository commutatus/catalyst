class AddFieldsToDemoForm < ActiveRecord::Migration[8.1]
  def change
    add_column :demo_forms, :email, :string
    add_column :demo_forms, :phone, :string
    add_column :demo_forms, :theme_color, :string
  end
end
