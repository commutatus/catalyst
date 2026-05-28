Rails.application.reloader.to_prepare do
  CmAdmin.configure do |config|
    # Sets the default layout to be used for admin
    config.layout = 'admin'
    config.included_models = [Constant, User, CmRole, DemoForm, CmPlatformSetting, CmCronJob, CmCronJobLog,
                              CmSupportTicket, ApiToken, CmPrompt]
    config.project_name = Rails.configuration.x.project_settings.name
    config.auth_method = :password
    config.mcp_enabled = true
  end
end
