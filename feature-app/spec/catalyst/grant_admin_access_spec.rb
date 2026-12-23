require "rails_helper"
require "open3"
require "tempfile"

RSpec.describe "Granting the Admin role access from the seeds" do
  describe "Catalyst::Role.grant_admin_access!" do
    let(:role) { Catalyst::Role.find_or_create_by!(name: "Admin") }

    def permissions_for(model_name)
      role.ct_permissions.where(ar_model_name: model_name).pluck(:action_name, :scope_name).to_h
    end

    it "creates the Admin role when it is missing" do
      Catalyst::Role.where(name: "Admin").update_all(name: "Seeded Admin")

      expect { Catalyst::Role.grant_admin_access! }.to change { Catalyst::Role.where(name: "Admin").count }.from(0).to(1)
    end

    it "grants every action the role page offers, plus create and update" do
      role.ct_permissions.delete_all

      expect(Catalyst::Role.grant_admin_access!).to eq(role)

      actions = Catalyst::Model.find_by(name: "BlogPost").available_actions.map(&:name).uniq - %w[custom_action custom_action_modal]
      expect(permissions_for("BlogPost")).to eq(actions.index_with { "all" })
    end

    it "only grants models in config.included_models" do
      role.ct_permissions.delete_all
      allow(Catalyst.config).to receive(:included_models).and_return([BlogPost])

      Catalyst::Role.grant_admin_access!

      expect(role.ct_permissions.distinct.pluck(:ar_model_name)).to eq(["BlogPost"])
    end

    it "changes nothing when it runs again" do
      Catalyst::Role.grant_admin_access!

      expect { Catalyst::Role.grant_admin_access! }.not_to change { Catalyst::Permission.order(:id).map(&:attributes) }
    end

    it "keeps the scope of existing permissions" do
      role.ct_permissions.where(ar_model_name: "LeaveRequest").delete_all
      role.ct_permissions.create!(ar_model_name: "LeaveRequest", action_name: "index", scope_name: "user_only")
      role.ct_permissions.create!(ar_model_name: "LeaveRequest", action_name: "create", scope_name: "user_only")

      Catalyst::Role.grant_admin_access!

      expect(permissions_for("LeaveRequest")).to include("index" => "user_only", "new" => "user_only", "create" => "user_only", "show" => "all")
    end
  end

  describe "opening a newly registered model", type: :request do
    it "works for an Admin once the access is granted" do
      role = Catalyst::Role.grant_admin_access!
      role.ct_permissions.where(ar_model_name: "BlogCategory").delete_all
      catalyst_sign_in(role:)

      get "/catalyst/blog_categories"
      expect(response).to redirect_to("/catalyst/access-denied")

      Catalyst::Role.grant_admin_access!

      get "/catalyst/blog_categories"
      expect(response).to have_http_status(:ok)
    end
  end

  describe "database tasks" do
    let(:env_number) { "#{ENV["TEST_ENV_NUMBER"]}_seeds" }
    let(:database) { "#{Rails.configuration.x.project_settings.slug}_test#{env_number}" }

    # db/schema.rb names the newest Rails version, which older ones in the appraisal matrix refuse to load.
    let(:schema_file) do
      Tempfile.create(["schema", ".rb"]).tap do |file|
        file.write(Rails.root.join("db/schema.rb").read.sub(/Schema\[[\d.]+\]/, "Schema[#{ActiveRecord::Migration.current_version}]"))
        file.close
      end
    end

    before do
      with_connection("postgres") do |connection|
        connection.exec("DROP DATABASE IF EXISTS #{database}")
        connection.exec("CREATE DATABASE #{database}")
      end
    end

    after do
      File.delete(schema_file.path)
      with_connection("postgres") { |connection| connection.exec("DROP DATABASE IF EXISTS #{database}") }
    end

    # CREATE DATABASE can't run in the example's transaction.
    def with_connection(dbname)
      config = ActiveRecord::Base.connection_db_config.configuration_hash
      connection = PG.connect(dbname:, host: config[:host], port: config[:port], user: config[:username], password: config[:password])
      yield connection
    ensure
      connection&.close
    end

    def run_task(task)
      env = {"TEST_ENV_NUMBER" => env_number, "RAILS_ENV" => "test", "SCHEMA" => schema_file.path}
      output, status = Open3.capture2e(env, "bin/rails", task, chdir: Rails.root.to_s)
      expect(status).to be_success, output
    end

    def admin_permissions
      with_connection(database) do |connection|
        connection.exec(<<~SQL).values
          SELECT ar_model_name, action_name, scope_name FROM ct_permissions
          JOIN ct_roles ON ct_roles.id = ct_role_id WHERE ct_roles.name = 'Admin' ORDER BY 1, 2
        SQL
      end
    end

    def expect_full_access(permissions)
      expect(permissions.map(&:first).uniq).to match_array(Catalyst.config.included_models.map(&:to_s))
      expect(permissions.map { |model_name, action_name, _scope_name| [model_name, action_name] }).to eq(permissions.map { |row| row.first(2) }.uniq)
    end

    it "grants every permission when db:setup seeds an empty database" do
      run_task("db:setup")

      expect_full_access(admin_permissions)
    end

    it "grants every permission when db:prepare seeds an empty database, and db:seed restores missing ones" do
      run_task("db:prepare")
      permissions = admin_permissions
      expect_full_access(permissions)

      with_connection(database) do |connection|
        connection.exec("DELETE FROM ct_permissions WHERE ar_model_name = 'BlogPost'")
        connection.exec("UPDATE ct_permissions SET scope_name = 'user_only' WHERE ar_model_name = 'LeaveRequest' AND action_name = 'index'")
      end
      run_task("db:seed")

      narrowed = permissions.map { |permission| (permission.first(2) == %w[LeaveRequest index]) ? %w[LeaveRequest index user_only] : permission }
      expect(admin_permissions).to eq(narrowed)
    end
  end
end
