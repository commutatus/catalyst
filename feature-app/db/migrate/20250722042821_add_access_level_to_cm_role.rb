class AddAccessLevelToCmRole < ActiveRecord::Migration[8.0]
  def change
    add_column :cm_roles, :access_level, :integer, default: 1
  end
end
