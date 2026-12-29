require "rails/generators"
require "rails/generators/active_record"
require "shellwords"

module Catalyst
  module Generators
    class SetupGenerator < Rails::Generators::Base
      include ActiveRecord::Generators::Migration

      DEFAULT_PATH = "/catalyst".freeze
      USER_MODEL = "app/models/user.rb".freeze
      INITIALIZER = "config/initializers/catalyst.rb".freeze
      MAX_MIGRATION_ROUNDS = 5

      source_root File.expand_path("templates", __dir__)

      desc "Sets up Catalyst with password sign-in, roles, an admin user for development and a Users page"

      class_option :path, type: :string, default: DEFAULT_PATH, desc: "Where to mount the admin"
      class_option :email, type: :string, default: "admin@example.com", desc: "Email of the development admin user"
      class_option :password, type: :string, default: "password", desc: "Password of the development admin user"
      class_option :deploy_buttons, type: :boolean, default: true, desc: "Add Render and Replit deploy buttons"

      def check_app
        if File.exist?(in_app(INITIALIZER))
          raise Thor::Error, "Catalyst is already set up here (#{INITIALIZER} exists)."
        end
        return if !user_model? || File.read(in_app(USER_MODEL)).match?(/^\s*devise\b/)

        raise Thor::Error, "#{USER_MODEL} doesn't use Devise, so its sign-in can't be set up automatically. " \
          "Follow https://docs.catalyst.betterplatforms.net/docs/getting-started/installation instead."
      end

      def install_catalyst
        unless File.read(in_app("Gemfile")).match?(/^\s*gem ["']paper_trail["']/)
          gem "paper_trail"
          run! "bundle install"
        end
        rails! "generate catalyst:install"
        gsub_file "config/routes.rb", %(mount Catalyst::Engine => "#{DEFAULT_PATH}"), %(mount Catalyst::Engine => "#{mount_path}")
      end

      def add_sign_in
        @new_user_model = !user_model?
        return add_role_to_existing_user unless @new_user_model

        rails! "generate devise:install"
        rails! "generate devise User"
        template "setup/user.rb.tt", USER_MODEL, force: true
        # Devise's fixtures share a blank email, which its own unique index rejects.
        copy_file "setup/users.yml", "test/fixtures/users.yml", force: true if File.exist?(in_app("test/fixtures/users.yml"))
        gsub_file "config/routes.rb", /^\s*devise_for :users\n/, ""
        route %(root to: redirect("#{mount_path}")) unless File.read(in_app("config/routes.rb")).match?(/^\s*root\b/)
        route File.read(template_path("sign_in_routes.rb.tt"))
      end

      def add_admin_files
        copy_file "application_controller.rb", "app/controllers/catalyst/application_controller.rb"
        copy_file "authentication.rb", "app/controllers/concerns/authentication.rb", skip: true
        copy_file "current.rb", "app/models/current.rb", skip: true
        template "setup/initializer.rb.tt", INITIALIZER, force: true
        template "setup/user_admin.rb.tt", "app/models/concerns/catalyst/admin/user.rb"
        copy_file "setup/custom_helper.rb", "app/helpers/catalyst/custom_helper.rb"
      end

      def add_roles
        rails! "generate catalyst:install_role"
        migration_template "setup/add_ct_role_to_users.rb.tt", "db/migrate/add_ct_role_to_users.rb"
        rails! "db:migrate"
      end

      def run_remaining_migrations
        rails! "generate catalyst:add_audit_metadata_to_versions"
        rails! "db:migrate"

        MAX_MIGRATION_ROUNDS.times do
          before = migration_files
          rails! "catalyst:install_migrations"
          break if migration_files == before

          rails! "db:migrate"
        end
        # Tests load the app before their schema, which fails without these tables.
        rails! "db:test:prepare"
      end

      def add_seeds
        seeds = ERB.new(File.read(template_path("seeds.rb.tt")), trim_mode: "-").result(binding)
        append_to_file "db/seeds.rb", "\n#{seeds}"
        # Not db:seed, which would run the app's own seeds too.
        run! "bin/rails runner #{Shellwords.escape(seeds)}"
      end

      def build_stylesheets
        create_file "app/assets/builds/.keep" unless File.exist?(in_app("app/assets/builds/.keep"))
        unless File.exist?(in_app(".gitignore")) && File.read(in_app(".gitignore")).include?("app/assets/builds")
          append_to_file ".gitignore", "\n/app/assets/builds/*\n!/app/assets/builds/.keep\n"
        end
        rails! "catalyst:scss:build"
      end

      def add_deploy_buttons
        rails! "generate catalyst:deploy_buttons" if options[:deploy_buttons]
      end

      def show_next_steps
        say "\n✅ Catalyst is ready. Start the server and open #{mount_path}", :green
        if @new_user_model
          say "   Sign in as #{options[:email]} with the password #{options[:password]} (development and test only)."
        else
          say "   Give yourself access first, in the console: " \
            'User.find_by!(email: "you@example.com").update!(ct_role: Catalyst::Role.find_by!(name: "Admin"))'
        end
        say "👉 Next, add your models: https://docs.catalyst.betterplatforms.net/docs/getting-started/quickstart"
      end

      private

      def mount_path = "/#{options[:path].delete_prefix("/")}"

      def template_path(name) = File.join(self.class.source_root, "setup", name)

      def add_role_to_existing_user
        inject_into_class USER_MODEL, "User", <<-RUBY
  include Catalyst::Admin::User
  belongs_to :ct_role, class_name: "Catalyst::Role", optional: true
  delegate :name, to: :ct_role, prefix: true, allow_nil: true

        RUBY
      end

      def app_name = Rails.application.class.module_parent_name.titleize

      def user_model? = File.exist?(in_app(USER_MODEL))

      def in_app(path) = File.join(destination_root, path)

      def migration_files = Dir.children(in_app("db/migrate")).sort

      def rails!(command) = run!("bin/rails #{command}")

      def run!(command) = run(command, abort_on_failure: true)
    end
  end
end
