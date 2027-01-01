require "rails_helper"
require "open3"
require "tmpdir"
require "catalyst/css_bundler"
require "generators/catalyst/install_generator"
require "generators/catalyst/install_role_generator"

RSpec.describe "Installing Catalyst on a new app" do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migrate_dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(migrate_dir) }

  # The DDL runs inside the example's transaction, so it is rolled back afterwards.
  def run_template(template_name)
    path = Catalyst::Upgrade::MigrationInstaller.install([template_name], migrate_dir).first
    container = Module.new
    container.module_eval(File.read(path), path)
    migration = container.const_get(container.constants.first)
    ActiveRecord::Migration.suppress_messages { migration.new.migrate(:up) }
  end

  it "loads money-rails without the host app requiring it" do
    script = 'require "rails"; require "active_record/railtie"; require "better-platforms-catalyst"; Money.setup_defaults'
    output, status = Open3.capture2e(RbConfig.ruby, "-rbundler/setup", "-e", script, chdir: Rails.root.to_s)

    expect(status).to be_success, output
  end

  describe "migration templates" do
    it "enables citext in every template that uses it" do
      sources = Dir[File.join(Catalyst::Upgrade::MigrationChecker::MIGRATIONS_PATH, "*.tt")].to_h { |path| [File.basename(path), File.read(path)] }
      using_citext = sources.select { |_name, source| source.match?(/t\.citext|:citext/) }

      expect(using_citext).not_to be_empty
      expect(using_citext.reject { |_name, source| source.match?(/enable_extension ["']citext["'] unless/) }.keys).to be_empty
    end

    it "creates unique indexes on the platform setting name and slug" do
      connection.drop_table :ct_platform_settings
      run_template("create_ct_platform_settings")

      unique_columns = connection.indexes(:ct_platform_settings).select(&:unique).map(&:columns)
      expect(unique_columns).to contain_exactly(["name"], ["slug"])
      expect(connection.foreign_keys(:ct_platform_settings).map(&:to_table)).to eq(["constants"])
    end

    it "creates api_tokens as the model expects, with nothing left to upgrade" do
      # An empty folder, so only the database decides what is pending.
      offered_migrations = -> { Catalyst::Upgrade::MigrationChecker.pending_migrations(migrate_dir: File.join(migrate_dir, "none"), strict: true) }
      table_structure = lambda do
        columns = connection.columns(:api_tokens).map { |column| [column.name, column.sql_type, column.null, column.default] }
        indexes = connection.indexes(:api_tokens).map { |index| [index.name, index.columns, index.unique] }
        [columns.sort, indexes.sort, connection.foreign_keys(:api_tokens).map(&:to_table)]
      end
      expected_structure = table_structure.call
      connection.drop_table :api_tokens
      expect(offered_migrations.call).to include("create_api_tokens")

      run_template("create_api_tokens")

      expect(table_structure.call).to eq(expected_structure)
      expect(offered_migrations.call.grep(/api_token/)).to be_empty
    end

    it "creates platform settings when the app has no constants table" do
      connection.drop_table :ct_platform_settings
      connection.drop_table :constants, force: :cascade
      run_template("create_ct_platform_settings")

      expect(connection.column_exists?(:ct_platform_settings, :category_id)).to be(true)
      expect(connection.foreign_keys(:ct_platform_settings)).to be_empty
    end
  end

  describe Catalyst::Generators::InstallGenerator do
    subject(:generator) { described_class.new([], {}, destination_root: migrate_dir) }

    it "mounts the engine at /catalyst" do
      allow(generator).to receive_messages(generate: nil, rake: nil, route: nil)

      expect { generator.copy_initializer }.to output.to_stdout

      expect(generator).to have_received(:route).with('mount Catalyst::Engine => "/catalyst"')
    end

    it "keeps its own i18n initializer when the i18n-active_record generator runs" do
      allow(generator).to receive_messages(generate: nil, rake: nil, route: nil)
      allow(generator).to receive(:generate).with("i18n:active_record:install", any_args) do |name, *args|
        Rails::Generators.invoke(name, [*args, "--quiet"], destination_root: migrate_dir)
      end

      expect { generator.copy_initializer }.to output.to_stdout

      expect(File.read(File.join(migrate_dir, "config/initializers/i18n_active_record.rb")))
        .to eq(File.read(File.join(described_class.source_root, "i18n_active_record.rb")))
      expect(Dir.children(File.join(migrate_dir, "db/migrate"))).to include(a_string_ending_with("_create_translations.rb"))
    end
  end

  describe "i18n initializer template" do
    let(:initializer) { File.join(Catalyst::Generators::InstallGenerator.source_root, "i18n_active_record.rb") }

    # Runs in its own process because the initializer replaces I18n.backend and patches the Simple backend.
    def boot_with(database_config, script, before: "")
      setup = <<~RUBY
        require "active_record"
        #{before}
        ActiveRecord::Base.establish_connection(JSON.parse(ENV.fetch("DATABASE_CONFIG")))
        load ENV.fetch("INITIALIZER")
      RUBY
      config = ActiveRecord::Base.connection_db_config.configuration_hash.merge(database_config)
      env = {"DATABASE_CONFIG" => config.to_json, "INITIALIZER" => initializer}
      Open3.capture2e(env, RbConfig.ruby, "-rbundler/setup", "-rjson", "-e", setup + script, chdir: Rails.root.to_s)
    end

    it "boots without database translations when the database or the table is missing" do
      [{database: "catalyst_missing_database"}, {schema_search_path: "catalyst_missing_schema"}].each do |database_config|
        output, status = boot_with(database_config, "puts I18n.backend.class, I18n.t(:missing, default: 'fallback')")

        expect(status).to be_success, output
        expect(output).to end_with("I18n::Backend::Simple\nfallback\n")
      end
    end

    it "boots without a database server only in database and asset tasks" do
      {true => "I18n::Backend::Simple", false => "ActiveRecord::ConnectionNotEstablished"}.each do |excluded, expected|
        before = "module Catalyst; class Engine; def self.rake_task_excluded? = #{excluded}; end; end"
        output, status = boot_with({port: 1}, "puts I18n.backend.class", before:)

        expect(status.success?).to be(excluded), output
        expect(output).to include(expected)
      end
    end

    it "returns database translations once the table exists" do
      output, status = boot_with({}, <<~RUBY)
        Translation.transaction do
          Translation.create!(locale: "en", key: "fresh_install.greeting", value: "Hello from the database")
          puts I18n.t("fresh_install.greeting")
          raise ActiveRecord::Rollback
        end
      RUBY

      expect(status).to be_success, output
      expect(output).to end_with("Hello from the database\n")
    end

    it "still raises other database errors" do
      output, status = boot_with({host: "localhost", port: 1}, "")

      expect(status).not_to be_success
      expect(output).to include("ActiveRecord::ConnectionNotEstablished")
    end
  end

  describe Catalyst::Generators::InstallRoleGenerator do
    subject(:generator) { described_class.new([], {}, destination_root: migrate_dir) }

    before do
      allow(generator).to receive(:generate)
      allow(generator).to receive(:rake)
      allow(generator).to receive(:puts)
    end

    it "creates the role columns Catalyst::Role needs" do
      generator.create_migration

      expect(generator).to have_received(:generate).with("migration", a_string_including("created_by_id:bigint", "updated_by_id:bigint"))
      expect(Dir.children(File.join(migrate_dir, "db/migrate"))).to contain_exactly(
        a_string_ending_with("_add_is_catalyst_ai_enabled_to_ct_roles.rb"), a_string_ending_with("_add_is_sidekiq_enabled_to_ct_roles.rb")
      )
    end

    it "installs PaperTrail only when the versions table is missing" do
      generator.create_migration
      expect(generator).not_to have_received(:generate).with("paper_trail:install")

      allow(connection).to receive(:table_exists?).and_call_original
      allow(connection).to receive(:table_exists?).with(:versions).and_return(false)
      generator.create_migration
      expect(generator).to have_received(:generate).with("paper_trail:install")
    end

    it "grants the Admin role the models that are still pending in a generator" do
      # A new app has no Admin role, but the seeds create one with permissions for every model.
      Catalyst::Role.where(name: "Admin").update_all(name: "Seeded Admin")
      model = Catalyst::Model.find_by(name: "Catalyst::FileImport")
      entity = Catalyst::FileImport
      allow(Catalyst.config).to receive(:catalyst_models).and_return([])
      allow(Catalyst).to receive(:pending_models).and_return({entity => proc {}}.compare_by_identity)
      allow(Catalyst).to receive(:initialize_model).with(entity) { Catalyst.config.catalyst_models << model }

      generator.create_default_role

      role = Catalyst::Role.find_by!(name: "Admin")
      expect(role.ct_permissions.pluck(:ar_model_name).uniq).to eq(["Catalyst::FileImport"])
      expect(role.ct_permissions.pluck(:action_name)).to include("index")
    end
  end

  describe "Catalyst.default_per_page" do
    it "uses the app's DEFAULT_PER_PAGE when it is defined" do
      stub_const("DEFAULT_PER_PAGE", 35)
      expect(Catalyst.default_per_page).to eq(35)
    end

    it "falls back to 20" do
      hide_const("DEFAULT_PER_PAGE")
      expect(Catalyst.default_per_page).to eq(20)
    end
  end

  describe "Catalyst::CssBundler.sass_build_command" do
    let(:host_stylesheet) { "app/assets/stylesheets/application.scss" }

    before { allow(Rails).to receive(:root).and_return(Pathname(migrate_dir)) }

    it "leaves out application.scss when the app has none" do
      expect(Catalyst::CssBundler.sass_build_command).not_to include(host_stylesheet)
    end

    it "builds application.scss when the app has one" do
      FileUtils.mkdir_p(File.join(migrate_dir, "app/assets/stylesheets"))
      FileUtils.touch(File.join(migrate_dir, host_stylesheet))

      expect(Catalyst::CssBundler.sass_build_command).to include("#{migrate_dir}/#{host_stylesheet}:")
    end
  end
end
