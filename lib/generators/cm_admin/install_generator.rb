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
        copy_file "migration/create_cm_index_preferences.rb", "db/migrate/#{timestamp}_create_cm_index_preferences.rb"
        copy_file 'migrations/migrate_file_exports.rb', "db/migrate/#{timestamp}_create_file_exports.rb"
        copy_file "translations/migrate/create_translations.rb", "db/migrate/#{timestamp}_create_translations.rb"
        rake 'db:migrate'
      end
    end
  end
end
