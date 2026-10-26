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
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/create_cm_index_preferences.tt", "db/migrate/#{timestamp}_create_cm_index_preferences.rb"
        template 'migrations/migrate_file_exports.tt', "db/migrate/#{timestamp}_create_file_exports.rb"
        template 'migrations/improve_file_import.tt', "db/migrate/#{timestamp.to_i + 1}_improve_file_import.rb"
        generate 'i18n:active_record:install'
        rake 'db:migrate'
      end
    end
  end
end
