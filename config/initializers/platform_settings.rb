# frozen_string_literal: true

PLATFORM_SETTINGS = {}.with_indifferent_access

Rails.application.config.after_initialize do
  if ActiveRecord::Base.connection.data_sources.include?('cm_platform_settings')
    if defined?(::CmPlatformSetting)
      ::CmPlatformSetting.find_each do |platform_setting|
        PLATFORM_SETTINGS[platform_setting.slug] = platform_setting.value
      end

      PLATFORM_SETTINGS.freeze
    end
  end
rescue StandardError => e
  Rails.logger.error "Error loading platform settings: #{e.message}"
end
