# config/initializers/platform_settings.rb
PLATFORM_SETTINGS = {}.with_indifferent_access

Rails.application.config.after_initialize do
  if ActiveRecord::Base.connection.data_sources.include?('cm_platform_settings') &&
     defined?(::CmPlatformSetting)

    ::CmPlatformSetting.find_each do |platform_setting|
      PLATFORM_SETTINGS[platform_setting.slug] = if platform_setting.document.attached?
                                                   -> { platform_setting.document.url }
                                                 else
                                                   platform_setting.value
                                                 end
    end

    PLATFORM_SETTINGS.freeze
  end
end
