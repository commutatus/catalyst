Rails.application.reloader.to_prepare do
  CmAdmin.configure do |config|
    # Sets the default layout to be used for admin
    config.layout = 'admin'
    config.included_models = [Constant, User, CmRole, DemoForm, CmPlatformSetting]
    config.project_name = Rails.configuration.x.project_settings.name
    config.display_date_format = "d-m-Y"
    config.display_datetime_format = "d-m-Y H:i"
  end
end
