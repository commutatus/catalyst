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
        generate 'migration',
                 'CreateFileImport associated_model_name:string associated_model_id:integer added_by:references{polymorphic} error_report:jsonb completed_at:datetime status:integer'
        template "migrations/create_cm_index_preferences.tt", "db/migrate/#{next_migration_version}_create_cm_index_preferences.rb"
        template 'migrations/migrate_file_exports.tt', "db/migrate/#{next_migration_version}_create_ct_file_exports.rb"
        generate 'i18n:active_record:install'
        rake 'db:migrate'
      end

      private

      # Each migration needs a unique version that sorts after the ones already in
      # db/migrate, including those generated moments earlier in this run.
      def next_migration_version
        latest = Dir.glob(File.join(destination_root, 'db/migrate/*.rb')).map { |path| File.basename(path).to_i }.max.to_i
        [Time.now.utc.strftime('%Y%m%d%H%M%S').to_i, latest + 1].max
      end
    end
  end
end
