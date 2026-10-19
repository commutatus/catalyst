class AddDescriptionToApiTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :api_tokens, :description, :text unless column_exists?(:api_tokens, :description)
  end
end
