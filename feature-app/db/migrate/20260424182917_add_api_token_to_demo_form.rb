class AddApiTokenToDemoForm < ActiveRecord::Migration[8.1]
  def change
    add_column :demo_forms, :api_token, :string
  end
end
