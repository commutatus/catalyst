require "rails_helper"
require "tmpdir"

RSpec.describe "Catalyst table rename" do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migration_path) { Dir[Rails.root.join("db/migrate/*_rename_cm_tables_to_catalyst.rb")].first }

  def migration
    require migration_path
    RenameCmTablesToCatalyst.new.tap { |instance| instance.verbose = false }
  end

  def reset_schema_cache
    connection.schema_cache.clear!
    ActiveRecord::Base.descendants.each(&:reset_column_information)
  end

  # Async jobs and server threads left over from earlier specs can still use these tables, and the renames
  # then deadlock against them. NOWAIT never deadlocks, and holding every lock keeps other sessions out.
  def lock_tables
    tables = connection.tables.map { |table| connection.quote_table_name(table) }.join(", ")
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 10
    begin
      connection.transaction(requires_new: true) { connection.execute("LOCK TABLE #{tables} IN ACCESS EXCLUSIVE MODE NOWAIT") }
    rescue ActiveRecord::LockWaitTimeout
      raise if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.1
      retry
    end
  end

  # The test database is already renamed: running the migration down and up again inside a transaction
  # exercises it on a database with the old names, then rolls everything back.
  around do |example|
    ActiveRecord::Base.transaction(requires_new: true) do
      lock_tables
      example.run
      raise ActiveRecord::Rollback
    end
  ensure
    reset_schema_cache
  end

  describe "the migration" do
    it "puts back the Catalyst names when run down" do
      migration.migrate(:down)

      expect(connection.table_exists?(:cm_roles)).to be(true)
      expect(connection.table_exists?(:ct_roles)).to be(false)
      expect(connection.table_exists?(:cm_roles_ct_user_groups)).to be(true)
      expect(connection.column_exists?(:cm_permissions, :cm_role_id)).to be(true)
      expect(connection.indexes(:cm_permissions).map(&:name)).to include("index_cm_permissions_on_model_action_role")
      expect(connection.indexes(:users).map(&:name)).to include("index_users_on_cm_role_id")
      expect(connection.views).not_to include("cm_roles")
    end

    it "renames tables, columns and indexes, and keeps the old names as views" do
      migration.migrate(:down)
      migration.migrate(:up)

      expect(connection.tables).to include("ct_roles", "ct_permissions", "ct_roles_user_groups", "ct_support_tickets")
      expect(connection.tables).not_to include("cm_roles", "cm_permissions")
      expect(connection.column_exists?(:ct_permissions, :ct_role_id)).to be(true)
      expect(connection.column_exists?(:ct_oauth_tokens, :ct_oauth_grant_id)).to be(true)
      expect(connection.column_exists?(:ct_support_tickets, :ct_bridge_ticket_id)).to be(true)
      expect(connection.column_exists?(:ct_support_tickets, :catalyst_version)).to be(true)
      expect(connection.column_exists?(:ct_support_tickets, :catalyst_installation_id)).to be(true)
      expect(connection.column_exists?(:ct_support_tickets, :cm_admin_installation_id)).to be(false)
      expect(connection.column_exists?(:ct_webhook_events, :ct_service)).to be(true)
      ticket_id_columns = connection.columns(:ct_support_tickets).select { |c| %w[ct_bridge_ticket_id platform_ticket_id catalyst_installation_id].include?(c.name) }
      expect(ticket_id_columns.map(&:sql_type).uniq).to eq(["bigint"])
      expect(connection.columns(:cm_support_tickets).map(&:name)).to include("cm_bridge_ticket_id", "cm_admin_installation_id")
      expect(connection.indexes(:ct_permissions).map(&:name)).to include("index_ct_permissions_on_model_action_role")
      expect(connection.indexes(:users).map(&:name)).to include("index_users_on_ct_role_id")
      expect(connection.views).to include("cm_roles", "cm_permissions", "cm_roles_ct_user_groups")
      expect(connection.column_exists?(:users, :ct_role_id)).to be(true)
    end

    it "lets servers on the previous release read and write through the views" do
      migration.migrate(:down)
      role_id = connection.select_value("INSERT INTO cm_roles (name, created_at, updated_at) VALUES ('Old release', now(), now()) RETURNING id")
      migration.migrate(:up)

      connection.execute(<<~SQL)
        INSERT INTO cm_permissions (cm_role_id, ar_model_name, action_name, created_at, updated_at)
        VALUES (#{role_id}, 'User', 'index', now(), now())
      SQL

      expect(connection.select_value("SELECT name FROM cm_roles WHERE id = #{role_id}")).to eq("Old release")
      expect(connection.select_value("SELECT count(*) FROM ct_permissions WHERE ct_role_id = #{role_id}")).to eq(1)
      expect(connection.select_value("SELECT is_catalyst_ai_enabled FROM cm_roles WHERE id = #{role_id}")).to be(false)
    end

    it "rewrites stored Catalyst class names" do
      migration.migrate(:down)
      role_id = connection.select_value("INSERT INTO cm_roles (name, created_at, updated_at) VALUES ('Admin 2', now(), now()) RETURNING id")
      connection.execute(<<~SQL)
        INSERT INTO versions (item_type, item_id, event, created_at) VALUES ('CmRole', #{role_id}, 'create', now());
        INSERT INTO cm_permissions (cm_role_id, ar_model_name, action_name, created_at, updated_at)
        VALUES (#{role_id}, 'CmRole', 'index', now(), now())
      SQL
      migration.migrate(:up)

      expect(connection.select_values("SELECT DISTINCT item_type FROM versions WHERE item_id = #{role_id} AND item_type IN ('CmRole', 'Catalyst::Role')")).to eq(["Catalyst::Role"])
      expect(connection.select_value("SELECT ar_model_name FROM ct_permissions WHERE ct_role_id = #{role_id}")).to eq("Catalyst::Role")
    end
  end

  describe Catalyst::Upgrade::MigrationChecker do
    let(:migrate_dir) { Dir.mktmpdir }

    after { FileUtils.remove_entry(migrate_dir) }

    it "finds nothing pending once the tables are renamed" do
      expect(described_class.pending_migrations(migrate_dir: migrate_dir, strict: true)).to be_empty
    end

    it "installs only the rename, and first, for an app with the Catalyst names" do
      migration.migrate(:down)
      reset_schema_cache

      pending = described_class.pending_migrations(migrate_dir: migrate_dir, strict: true)

      expect(pending.first).to eq("rename_cm_tables_to_catalyst")
      expect(pending).not_to include("create_ct_prompts", "create_join_table_ct_role_ct_user_group", "add_unique_index_to_ct_permissions")
    end
  end

  describe "dropping the compatibility views" do
    let(:migrate_dir) { Dir.mktmpdir }

    after { FileUtils.remove_entry(migrate_dir) }

    def pending
      Catalyst::Upgrade::MigrationChecker.pending_migrations(migrate_dir: migrate_dir, strict: true)
    end

    def drop_migration
      path = Catalyst::Upgrade::MigrationInstaller.install(["drop_cm_compatibility_views"], migrate_dir).first
      load path
      DropCmCompatibilityViews.new.tap { |instance| instance.verbose = false }
    end

    it "is not offered before Catalyst 11" do
      stub_const("Catalyst::VERSION", "10.4.0")

      expect(pending).not_to include("drop_cm_compatibility_views")
    end

    it "is offered from Catalyst 11 while the views exist, and drops them" do
      stub_const("Catalyst::VERSION", "11.0.0")
      Catalyst::Upgrade::CompatibilityViews.create(connection)
      expect(pending).to eq(["drop_cm_compatibility_views"])

      drop_migration.migrate(:up)

      expect(connection.views & Catalyst::Upgrade::CompatibilityViews::TABLES.keys).to be_empty
      expect(pending).to be_empty
    end

    it "recreates the views when rolled back" do
      migration = drop_migration
      migration.migrate(:up)
      migration.migrate(:down)

      expect(connection.views).to include("cm_roles", "cm_permissions", "cm_roles_ct_user_groups")
      expect(connection.columns(:cm_permissions).map(&:name)).to include("cm_role_id")
    end
  end

  describe Catalyst::Upgrade::ClassNameBackfill do
    it "rewrites class names written by servers on the previous release, and reports what it changed" do
      role = FactoryBot.create(:ct_role)
      connection.execute("UPDATE versions SET item_type = 'CmRole' WHERE item_type = 'Catalyst::Role' AND item_id = #{role.id}")

      expect(described_class.run).to include("versions.item_type" => be_positive)
      expect(described_class.run).to be_empty
      expect(role.versions.reload).not_to be_empty
    end
  end

  describe "stored class names" do
    it "writes the Catalyst names" do
      role = FactoryBot.create(:ct_role)
      role.ct_permissions.create!(ar_model_name: "Catalyst::Role", action_name: "index")

      expect(role.versions.last.item_type).to eq("Catalyst::Role")
      expect(connection.select_value("SELECT ar_model_name FROM ct_permissions WHERE ct_role_id = #{role.id}")).to eq("Catalyst::Role")
    end

    it "still reads Catalyst names" do
      role = FactoryBot.create(:ct_role)
      connection.execute(<<~SQL)
        INSERT INTO ct_permissions (ct_role_id, ar_model_name, action_name, created_at, updated_at)
        VALUES (#{role.id}, 'CmRole', 'show', now(), now())
      SQL
      version = PaperTrail::Version.create!(item_type: "CmRole", item_id: role.id, event: "update")

      expect(role.ct_permissions.reload.map(&:ar_model_name)).to eq(["Catalyst::Role"])
      expect(version.reload.item).to eq(role)
    end

    it "uses ct_role_id on permissions and users" do
      role = FactoryBot.create(:ct_role)
      permission = Catalyst::Permission.create!(ct_role_id: role.id, ar_model_name: "User", action_name: "index")

      expect(Catalyst::Permission.where(ct_role_id: role.id)).to contain_exactly(permission)
    end
  end
end
