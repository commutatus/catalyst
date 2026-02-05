require 'i18n/backend/active_record'

CmAdmin.configure do |config|
  # Sets the default layout to be used for admin
  config.layout = 'admin'
  config.included_models = [FileImport, FileExport]
end