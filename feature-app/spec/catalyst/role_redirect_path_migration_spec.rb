require "rails_helper"
require Rails.root.join("db/migrate/20261202090000_move_role_redirect_paths_to_catalyst_mount")

RSpec.describe MoveRoleRedirectPathsToCatalystMount do
  subject(:migration) { described_class.new.tap { |migration| migration.verbose = false } }

  def role_with_path(path)
    FactoryBot.create(:ct_role).tap { |role| role.update_column(:default_redirect_path, path) }
  end

  it "moves stored /cm_admin paths to /catalyst and leaves other paths alone" do
    nested = role_with_path("/cm_admin/leave_requests?tab=mine")
    root = role_with_path("/cm_admin")
    lookalike = role_with_path("/cm_admin_reports")
    other = role_with_path("/dashboard/cm_admin/users")

    migration.send(:move_stored_paths, from: "/cm_admin", to: "/catalyst")

    expect(nested.reload.default_redirect_path).to eq("/catalyst/leave_requests?tab=mine")
    expect(root.reload.default_redirect_path).to eq("/catalyst")
    expect(lookalike.reload.default_redirect_path).to eq("/cm_admin_reports")
    expect(other.reload.default_redirect_path).to eq("/dashboard/cm_admin/users")
  end

  it "defaults new roles to a path under the current mount" do
    expect(Catalyst::Role.column_defaults["default_redirect_path"]).to eq("#{Catalyst::Engine.mount_path}/users")
  end
end
