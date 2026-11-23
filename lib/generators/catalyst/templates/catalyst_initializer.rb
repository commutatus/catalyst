Catalyst.configure do |config|
  # Sets the default layout to be used for admin
  config.layout = "admin"
  config.included_models = [Catalyst::FileImport, Catalyst::FileExport]
end
