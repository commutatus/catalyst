# frozen_string_literal: true

module CmAdmin
  module CmPlatformSettingDefaults
    extend ActiveSupport::Concern

    included do
      const_set :DEFAULT_SETTINGS, [
        { name: 'Project Name', description: 'The title used to identify your project across the system.',
          value: Rails.application.config.x.project_settings.name },
        { name: 'Project Slug', description: 'The slug used to identify your project across the system.',
          value: Rails.application.config.x.project_settings.slug },
        { name: 'Logo URL', description: 'The URL of the logo which is applied in the sidebar.',
          value: Rails.application.config.x.project_settings.logo_url },
        { name: 'Favicon URL', description: 'The URL of the favicon.',
          value: Rails.application.config.x.project_settings.favicon_url },
        { name: 'Default Email', description: 'The primary email address used for notifications and communication.',
          value: Rails.application.config.x.project_settings.default_from_email, category: 'Emails' },
        { name: 'Login Layout', description: 'The layout style for login pages (Background Image or Split Screen).',
          value: 'background_image', category: 'Login Page', input_type: :single_select,
          collection: %w[background_image split_screen] },
        { name: 'Login Image', description: 'The background or side image for login pages.',
          category: 'Login Page', input_type: :single_file_upload }
      ].freeze
    end
  end
end
