# config/initializers/platform_settings.rb
PLATFORM_SETTINGS = {}.with_indifferent_access

Rails.application.config.after_initialize do
  if ActiveRecord::Base.connection.data_sources.include?('cm_platform_settings') &&
     defined?(::CmPlatformSetting)

    ::CmPlatformSetting.find_each do |platform_setting|
      PLATFORM_SETTINGS[platform_setting.slug] = if platform_setting.file.attached?
                                                   -> { platform_setting.file.url }
                                                 else
                                                   platform_setting.value
                                                 end
    end

    PLATFORM_SETTINGS.freeze
  end
rescue StandardError => e
  Rails.logger.error "Error loading platform settings: #{e.message}"
end
