require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module FeatureApp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    # Some CI steps boot under the base bundle, which can be older than RAILS_TEST_VERSION.
    running_rails_version = Rails.version.split(".").first(2).join(".")
    config.load_defaults([ENV["RAILS_TEST_VERSION"] || "7.0", running_rails_version].min_by { |version| Gem::Version.new(version) })

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
    config.action_mailer.delivery_method = :postmark
    config.action_mailer.postmark_settings = {api_token: Rails.application.credentials.dig(:postmark, :api_token)}

    config.x.project_settings.name = "Catalyst - Feature Test App"
    config.x.project_settings.slug = "feature_test_app"
    config.x.project_settings.logo_url = "https://cm-asset-cdn-bucket.s3.ap-south-1.amazonaws.com/cm-badge.png"
    config.x.project_settings.favicon_url = "https://cm-asset-cdn-bucket.s3.ap-south-1.amazonaws.com/favicon-32x32.png"
    config.x.project_settings.default_from_email = "no-reply@commutatus.com"

    # Previews live with the specs so they can use the feature app's models and are reused by `render_preview` in component specs.
    config.view_component.previews.paths << Rails.root.join("spec/components/previews").to_s
    config.view_component.previews.default_layout = "component_preview"
    config.view_component.previews.controller = "ComponentPreviewController"

    config.active_record.yaml_column_permitted_classes = [Symbol, Hash, Array, ActiveSupport::TimeWithZone,
      ActiveSupport::TimeZone, ActiveSupport::HashWithIndifferentAccess,
      ActiveModel::Attribute.const_get(:FromDatabase), Time]
  end
end
