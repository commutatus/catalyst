# The engine moved from /cm_admin to /catalyst (config/routes.rb). Roles store their landing page as a
# path, and the column default was captured from the old mount path, so both are moved here.
class MoveRoleRedirectPathsToCatalystMount < ActiveRecord::Migration[8.0]
  def up
    change_column_default :ct_roles, :default_redirect_path, "/catalyst/users"
    move_stored_paths(from: "/cm_admin", to: "/catalyst")
  end

  def down
    change_column_default :ct_roles, :default_redirect_path, "/cm_admin/users"
    move_stored_paths(from: "/catalyst", to: "/cm_admin")
  end

  private

  def move_stored_paths(from:, to:)
    execute <<~SQL.squish
      UPDATE ct_roles
      SET default_redirect_path = #{quote(to)} || substr(default_redirect_path, #{from.length + 1})
      WHERE default_redirect_path = #{quote(from)}
        OR left(default_redirect_path, #{from.length + 1}) = #{quote("#{from}/")}
    SQL
  end
end
