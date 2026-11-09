require "rails_helper"

# Phase 0 spike for the Catalyst rename (see spec/catalyst_rename/README.md).
#
# Postgres has no CREATE SYNONYM, so the plan keeps old table names working with a view: rename
# `cm_roles` to `ct_roles` and create `cm_roles` as `SELECT * FROM ct_roles` in the same transaction.
# Simple single-table views are auto-updatable, so pods still running the old release keep reading
# and writing through the old name during a rolling deploy.
#
# Each example does the DDL inside a transaction that is rolled back afterwards, against the real
# `cm_roles`, `cm_permissions` and `users` tables, with their foreign keys, defaults and callbacks.
RSpec.describe "Catalyst rename: compatibility views for renamed tables" do
  let(:connection) { ActiveRecord::Base.connection }

  # Stands in for the renamed model in the new release.
  let(:ct_role_class) do
    Class.new(ApplicationRecord) do
      self.table_name = "ct_roles"
      def self.name = "CtRoleSpike"
    end
  end

  around do |example|
    ActiveRecord::Base.transaction(requires_new: true) do
      example.run
      raise ActiveRecord::Rollback
    end
  ensure
    reset_schema_information
  end

  def reset_schema_information
    connection.schema_cache.clear!
    [CmRole, CmPermission, User].each(&:reset_column_information)
    CmRole.reset_primary_key
    CmPermission.reset_primary_key
  end

  def rename_behind_view(old_name, new_name, copy_defaults: true)
    connection.rename_table(old_name, new_name)
    connection.execute("CREATE VIEW #{old_name} AS SELECT * FROM #{new_name}")
    copy_column_defaults(new_name, old_name) if copy_defaults
    reset_schema_information
  end

  # A view column has no default of its own. The generator would copy them from the base table.
  def copy_column_defaults(from_table, to_view)
    connection.columns(from_table).each do |column|
      next if column.default_function.nil? && column.default.nil?
      next if column.name == "id"

      default_sql = column.default_function || connection.quote(column.default)
      connection.execute("ALTER VIEW #{to_view} ALTER COLUMN #{column.name} SET DEFAULT #{default_sql}")
    end
  end

  describe "the old model, reading and writing through the view" do
    it "cannot find a primary key on a view, so the old model needs `id` declared" do
      rename_behind_view(:cm_roles, :ct_roles)

      expect(connection.primary_key("cm_roles")).to be_nil
      expect(CmRole.primary_key).to be_nil
    end

    it "creates, updates and destroys records once the primary key is declared" do
      rename_behind_view(:cm_roles, :ct_roles)
      CmRole.primary_key = "id"

      role = CmRole.create!(name: "Through the view")
      expect(role.id).to be_present
      expect(role.reload.default_redirect_path).to eq("/cm_admin/users")
      expect(role.is_catalyst_ai_enabled).to be(false)

      role.update!(name: "Renamed through the view")
      expect(ct_role_class.find(role.id).name).to eq("Renamed through the view")

      role.destroy!
      expect(ct_role_class.exists?(role.id)).to be(false)
    end

    it "fails NOT NULL columns on insert unless the view has the base table's defaults" do
      rename_behind_view(:cm_roles, :ct_roles, copy_defaults: false)
      CmRole.primary_key = "id"

      # Active Record writes every column on insert and takes its defaults from the view, which has none.
      expect { CmRole.create!(name: "No defaults") }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "keeps working for a process that cached the schema before the rename" do
      expect(CmRole.primary_key).to eq("id")
      CmRole.columns_hash

      connection.rename_table(:cm_roles, :ct_roles)
      connection.execute("CREATE VIEW cm_roles AS SELECT * FROM ct_roles")

      role = CmRole.create!(name: "Cached schema")
      expect(ct_role_class.find(role.id).name).to eq("Cached schema")
    end
  end

  describe "the new model and the old model side by side" do
    before do
      rename_behind_view(:cm_roles, :ct_roles)
      CmRole.primary_key = "id"
    end

    it "sees the same rows from both names" do
      new_side = ct_role_class.create!(name: "Written by the new release")
      old_side = CmRole.create!(name: "Written by the old release")

      expect(CmRole.where(id: [new_side.id, old_side.id]).count).to eq(2)
      expect(ct_role_class.where(id: [new_side.id, old_side.id]).count).to eq(2)
    end

    it "keeps foreign keys pointing at the renamed table" do
      role = ct_role_class.create!(name: "Referenced")
      user = FactoryBot.create(:user, cm_role_id: role.id)

      expect(user.reload.cm_role.name).to eq("Referenced")
      expect(connection.foreign_keys("users").map(&:to_table)).to include("ct_roles")
      expect { ct_role_class.delete(role.id) }.to raise_error(ActiveRecord::InvalidForeignKey)
    end

    it "renames the primary key sequence and indexes with the table" do
      expect(connection.pk_and_sequence_for("ct_roles").last.to_s).to end_with("ct_roles_id_seq")
      expect(connection.indexes("ct_roles").map(&:name)).to all(start_with("index_ct_roles_"))
    end
  end

  describe "a view that also renames a column" do
    it "lets the old model keep using cm_role_id on a table whose column is now ct_role_id" do
      connection.rename_table(:cm_permissions, :ct_permissions)
      connection.rename_column(:ct_permissions, :cm_role_id, :ct_role_id)
      columns = connection.columns(:ct_permissions).map(&:name)
      select_list = columns.map { |name| (name == "ct_role_id") ? "ct_role_id AS cm_role_id" : name }.join(", ")
      connection.execute("CREATE VIEW cm_permissions AS SELECT #{select_list} FROM ct_permissions")
      copy_column_defaults(:ct_permissions, :cm_permissions)
      reset_schema_information
      CmPermission.primary_key = "id"

      role = FactoryBot.create(:cm_role)
      permission = CmPermission.create!(cm_role_id: role.id, ar_model_name: "User", action_name: "index")

      expect(role.cm_permissions.reload).to contain_exactly(permission)
      expect(connection.select_value("SELECT ct_role_id FROM ct_permissions WHERE id = #{permission.id}")).to eq(role.id)
    end
  end

  describe "schema.rb" do
    it "does not dump views, so apps need structure.sql (or scenic) to keep the compatibility views" do
      rename_behind_view(:cm_roles, :ct_roles)

      dump = StringIO.new
      ActiveRecord::SchemaDumper.dump(connection.pool, dump)

      expect(dump.string).to include('create_table "ct_roles"')
      expect(dump.string).not_to include('"cm_roles"')
    end
  end
end
