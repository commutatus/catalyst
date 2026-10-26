# Models can't be autoloaded while the app initialises, so configure cm-admin
# once the app is ready to load them (and again after each code reload).
Rails.application.reloader.to_prepare do
  CmAdmin.configure do |config|
    # Sets the default layout to be used for admin
    config.layout = 'admin'
    config.included_models = [CtFileImport, CtFileExport]
  end
end
