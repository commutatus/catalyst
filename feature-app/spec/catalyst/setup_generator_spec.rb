require "rails_helper"
require "tmpdir"
require "generators/catalyst/setup_generator"
require "generators/catalyst/add_audit_metadata_to_versions_generator"

RSpec.describe Catalyst::Generators::SetupGenerator do
  subject(:generator) { described_class.new([], options, destination_root: app_dir, quiet: true) }

  let(:options) { {} }
  let(:app_dir) { Dir.mktmpdir }
  let(:commands) { [] }

  before do
    write "Gemfile", %(gem "paper_trail"\n)
    write "config/routes.rb", %(Rails.application.routes.draw do\n  mount Catalyst::Engine => "/catalyst"\nend\n)
    write "db/seeds.rb", ""
    allow(generator).to receive(:run) { |command, **| commands << command }
  end

  after { FileUtils.remove_entry(app_dir) }

  def write(path, content)
    file = File.join(app_dir, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, content)
  end

  def read(path) = File.read(File.join(app_dir, path))

  describe "checking the app" do
    it "stops when Catalyst is already set up" do
      write "config/initializers/catalyst.rb", ""

      expect { generator.check_app }.to raise_error(Thor::Error, /already set up/)
    end

    it "stops when the app signs users in without Devise" do
      write "app/models/user.rb", "class User < ApplicationRecord\n  has_secure_password\nend\n"

      expect { generator.check_app }.to raise_error(Thor::Error, /doesn't use Devise/)
    end

    it "accepts an app with Devise or without users" do
      expect { generator.check_app }.not_to raise_error
      write "app/models/user.rb", "class User < ApplicationRecord\n  devise :database_authenticatable\nend\n"
      expect { generator.check_app }.not_to raise_error
    end
  end

  describe "an app without users" do
    let(:options) { {path: "admin", email: "owner@example.com", password: "It's secret1"} }

    before do
      write "test/fixtures/users.yml", "one: {}\ntwo: {}\n"
      generator.install_catalyst
      generator.add_sign_in
      generator.add_admin_files
      generator.add_seeds
    end

    it "mounts the admin at the given path and adds the sign-in routes" do
      expect(read("config/routes.rb")).to include('mount Catalyst::Engine => "/admin"', 'root to: redirect("/admin")', "users/sessions#validate_credentials")
    end

    it "sets up password sign-in and a user model with a role" do
      expect(read("config/initializers/catalyst.rb")).to include("config.auth_method = :password", "User, Catalyst::Role")
      expect(read("app/models/user.rb")).to include(":catalyst_authenticatable", 'belongs_to :ct_role, class_name: "Catalyst::Role", optional: true')
      expect(read("test/fixtures/users.yml")).to include("one@example.com", "two@example.com")
    end

    it "creates the admin user from seeds that run again safely" do
      allow_any_instance_of(User).to receive(:password_match)
      seeds = read("db/seeds.rb")
      eval(seeds) # standard:disable Security/Eval
      expect { eval(seeds) }.not_to change(User, :count) # standard:disable Security/Eval

      user = User.find_by!(email: "owner@example.com")
      expect(user.valid_password?("It's secret1")).to be(true)
      expect(user.ct_role.ct_permissions.where(ar_model_name: "BlogPost", scope_name: "all").pluck(:action_name)).to include("index", "create", "destroy")
    end

    it "creates the first production user only from the environment variables" do
      allow_any_instance_of(User).to receive(:password_match)
      allow(Rails.env).to receive(:local?).and_return(false)
      allow(User).to receive(:none?).and_return(true, false)
      seeds = read("db/seeds.rb")
      expect { eval(seeds) }.not_to change(User, :count) # standard:disable Security/Eval

      stub_const("ENV", ENV.to_h.merge("FIRST_USER_EMAIL" => "first@example.com", "FIRST_USER_PASSWORD" => "It's secret2"))
      expect { 2.times { eval(seeds) } }.to change(User, :count).by(1) # standard:disable Security/Eval
      expect(User.find_by!(email: "first@example.com").ct_role.name).to eq("Admin")
    end

    it "sets the role's permissions in production only when it creates the role" do
      allow(User).to receive(:none?).and_return(false)
      allow(Rails.env).to receive(:local?).and_return(false)
      Catalyst::Role.where(name: "Admin").update_all(name: "Old admin")
      seeds = read("db/seeds.rb")
      eval(seeds) # standard:disable Security/Eval
      permissions = Catalyst::Role.find_by!(name: "Admin").ct_permissions
      expect(permissions.where(ar_model_name: "BlogPost").pluck(:action_name)).to include("index", "destroy")

      permissions.where(ar_model_name: "BlogPost", action_name: "destroy").destroy_all
      permissions.where(ar_model_name: "BlogCategory").destroy_all
      expect { eval(seeds) }.not_to change(permissions, :count) # standard:disable Security/Eval
    end

    it "leaves no role behind when its permissions can't be created" do
      Catalyst::Role.where(name: "Admin").update_all(name: "Old admin")
      allow(Catalyst.config).to receive(:catalyst_models).and_raise("broken model")

      expect { eval(read("db/seeds.rb")) }.to raise_error("broken model") # standard:disable Security/Eval
      expect(Catalyst::Role.where(name: "Admin")).not_to exist
    end

    it "writes Ruby files that parse" do
      Dir[File.join(app_dir, "**/*.rb")].each { |file| expect { RubyVM::InstructionSequence.compile_file(file) }.not_to raise_error }
    end
  end

  describe "an app that already uses Devise" do
    before do
      write "app/models/user.rb", "class User < ApplicationRecord\n  devise :database_authenticatable\nend\n"
      generator.add_sign_in
      generator.add_admin_files
      generator.add_seeds
    end

    it "keeps its sign-in and only adds the role and the Users page" do
      expect(read("app/models/user.rb")).to include("devise :database_authenticatable\n", "include Catalyst::Admin::User", "belongs_to :ct_role")
      expect(read("config/routes.rb")).not_to include("users/sessions")
      expect(read("config/initializers/catalyst.rb")).not_to include("auth_method")
      expect(read("db/seeds.rb")).to include("Catalyst::Role.find_or_create_by!")
      expect(read("db/seeds.rb")).not_to include("User")
    end
  end

  it "adds the deploy buttons unless told not to" do
    generator.add_deploy_buttons
    described_class.new([], {deploy_buttons: false}, destination_root: app_dir, quiet: true).tap { |other| expect(other).not_to receive(:run) }.add_deploy_buttons

    expect(commands).to eq(["bin/rails generate catalyst:deploy_buttons"])
  end

  it "keeps running migrations until none are pending" do
    write "db/migrate/1_first.rb", ""
    allow(generator).to receive(:run) do |command, **|
      commands << command
      write "db/migrate/2_second.rb", "" if command == "bin/rails catalyst:install_migrations"
    end

    generator.run_remaining_migrations

    expect(commands.count("bin/rails catalyst:install_migrations")).to eq(2)
    expect(commands.last).to eq("bin/rails db:test:prepare")
  end

  describe Catalyst::Generators::AddAuditMetadataToVersionsGenerator do
    it "numbers its migration after the newest one" do
      newest = 1.minute.from_now.utc.strftime("%Y%m%d%H%M%S").to_i
      write "db/migrate/#{newest}_create_versions.rb", ""
      audit = described_class.new([], {}, destination_root: app_dir, quiet: true)
      allow(audit).to receive_messages(missing_columns: %w[action_type action_name], say: nil)

      audit.add_audit_metadata

      expect(Dir.children(File.join(app_dir, "db/migrate"))).to include("#{newest + 1}_add_audit_metadata_to_versions.rb")
    end
  end
end
