require 'rails/generators'

module CmAdmin
  module Generators
    class AddTranslationGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "translations/migrate/create_translations.rb", "db/migrate/#{timestamp}_create_translations.rb"

        say "\n✅ Translation setup complete!"
        say "👉 Add `Translation` to `config.included_models` in `zcm_admin.rb`"
        say "⚙️  Then run `rails db:migrate`.\n"
      end
    end
  end
end
