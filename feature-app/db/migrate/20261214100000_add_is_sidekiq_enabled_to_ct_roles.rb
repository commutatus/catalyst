class AddIsSidekiqEnabledToCtRoles < ActiveRecord::Migration[8.0]
  def change
    add_column :ct_roles, :is_sidekiq_enabled, :boolean, default: false, null: false
  end
end
