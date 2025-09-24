# frozen_string_literal: true

PLATFORM_SETTINGS = {}.with_indifferent_access

Rails.application.config.after_initialize do
  if defined?(::CmPlatformSetting) && ::CmPlatformSetting.table_exists?
    ::CmPlatformSetting.find_each do |platform_setting|
      PLATFORM_SETTINGS[platform_setting.slug] = platform_setting.value
    end

    PLATFORM_SETTINGS.freeze
  end
end
