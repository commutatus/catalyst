require "rails/generators"
require "rails/generators/active_record"

module CmAdmin
  module Generators
    class InstallGenerator < Rails::Generators::Base
      include ActiveRecord::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      def copy_initializer
        generate "action_text:install"
        copy_file "custom.js", "app/assets/javascripts/cm_admin/custom.js"
        copy_file "custom.css", "app/assets/stylesheets/cm_admin/custom.css"
        remove_file "app/assets/stylesheets/actiontext.css"
        copy_file "application_policy.rb", "app/policies/application_policy.rb"
        route 'mount CmAdmin::Engine => "/admin"'
        migration_template "migrations/create_ct_file_imports.tt", "db/migrate/create_ct_file_imports.rb"
        migration_template "migrations/migrate_file_exports.tt", "db/migrate/create_ct_file_exports.rb"
        migration_template "migrations/create_cm_index_preferences.tt", "db/migrate/create_cm_index_preferences.rb"
        generate "i18n:active_record:install"
        rake "db:migrate"
        # Copied last: it references CtFileImport and CtFileExport, so every boot
        # above would fail if it existed before their tables did.
        copy_file "cm_admin_initializer.rb", "config/initializers/cm_admin.rb"
      end
    end
  end
end
