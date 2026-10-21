class AddNameToApiTokens < ActiveRecord::Migration[8.1]
  def up
    add_column :api_tokens, :name, :string unless column_exists?(:api_tokens, :name)
    ApiToken.where(name: nil).update_all(name: 'Unnamed Token')
  end

  def down
    remove_column :api_tokens, :name if column_exists?(:api_tokens, :name)
  end
end
