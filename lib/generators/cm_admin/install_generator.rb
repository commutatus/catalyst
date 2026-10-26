require 'rails/generators'

module CmAdmin
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def copy_initializer
        generate 'action_text:install'
        copy_file 'cm_admin_initializer.rb', 'config/initializers/zcm_admin.rb'
        copy_file 'custom.js', 'app/assets/javascripts/cm_admin/custom.js'
        copy_file 'custom.css', 'app/assets/stylesheets/cm_admin/custom.css'
        remove_file 'app/assets/stylesheets/actiontext.css'
        copy_file 'application_policy.rb', 'app/policies/application_policy.rb'
        route 'mount CmAdmin::Engine => "/admin"'
        template 'migrations/create_ct_file_imports.tt', "db/migrate/#{next_migration_version}_create_ct_file_imports.rb"
        template 'migrations/migrate_file_exports.tt', "db/migrate/#{next_migration_version}_create_ct_file_exports.rb"
        template 'migrations/create_cm_index_preferences.tt', "db/migrate/#{next_migration_version}_create_cm_index_preferences.rb"
        generate 'i18n:active_record:install'
        rake 'db:migrate'
      end

      private

      # Every migration needs a unique version, including those that
      # action_text:install has just copied in within the same second.
      def next_migration_version
        existing = Dir.glob(File.join(destination_root, 'db/migrate/*.rb')).map { |path| File.basename(path).to_i }
        [Time.now.utc.strftime('%Y%m%d%H%M%S').to_i, *existing.map(&:succ)].max
      end
    end
  end
end
