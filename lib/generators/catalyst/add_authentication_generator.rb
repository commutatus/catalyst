require "rails/generators"

module Catalyst
  module Generators
    class AddAuthenticationGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      # This generator is used to add authentication, if no auth system is present.
      # Adds authentication through devise and sets up the current user.
      def add_authentication
        gem "devise"
        generate "devise:install"
        model_name = ask("What would you like the user model to be called? [user]").presence || "user"
        scope = model_name.underscore
        generate "devise", model_name
        rake "db:migrate"
        copy_file "application_controller.rb", "app/controllers/catalyst/application_controller.rb"
        configure_authentication_hook(scope)
        copy_file "authentication.rb", "app/controllers/concerns/authentication.rb"
        gsub_file "app/controllers/concerns/authentication.rb", "current_user", "current_#{scope}"
        gsub_file "app/controllers/concerns/authentication.rb", "user_signed_in?", "#{scope}_signed_in?"
        gsub_file "app/controllers/concerns/authentication.rb", "store_location_for(:user,", "store_location_for(:#{scope},"
        copy_file "current.rb", "app/models/current.rb"
        inject_into_file "app/models/#{scope}.rb", before: "end\n" do
          <<-RUBY
  # Remove this once role is setup and mentioned in catalyst.rb
  def super_admin?
    true
  end
          RUBY
        end
      end

      private

      def configure_authentication_hook(scope)
        return if scope == "user"

        inject_into_file "config/initializers/catalyst.rb", after: "Catalyst.configure do |config|\n" do
          "  config.authenticate_with = :authenticate_#{scope}!\n"
        end
      end
    end
  end
end
