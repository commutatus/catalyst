require "rails/generators"
require "rails/generators/active_record"

module Catalyst
  module Generators
    class InstallGenerator < Rails::Generators::Base
      include ActiveRecord::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      def copy_initializer
        generate "action_text:install"
        copy_file "custom.js", "app/assets/javascripts/catalyst/custom.js"
        copy_file "custom.css", "app/assets/stylesheets/catalyst/custom.css"
        remove_file "app/assets/stylesheets/actiontext.css"
        route 'mount Catalyst::Engine => "/catalyst"'
        migration_template "migrations/create_ct_file_imports.tt", "db/migrate/create_ct_file_imports.rb"
        migration_template "migrations/migrate_file_exports.tt", "db/migrate/create_ct_file_exports.rb"
        migration_template "migrations/create_ct_index_preferences.tt", "db/migrate/create_ct_index_preferences.rb"
        copy_file "i18n_active_record.rb", "config/initializers/i18n_active_record.rb"
        # --skip keeps our initializer: the gem's own one stops the app from booting without a database.
        generate "i18n:active_record:install", "--skip"
        rake "db:migrate"
        copy_file "catalyst_initializer.rb", "config/initializers/catalyst.rb"
      end
    end
  end
end
