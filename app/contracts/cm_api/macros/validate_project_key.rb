Dry::Validation.register_macro(:validate_project_key) do
  if defined?(CmAdminInstallation)
    project = CmAdminInstallation.find_by(project_key: result[:project_key])
    key.failure('invalid project key') unless project.present?
  else
    key.failure('invalid project key') unless value == Rails.application.credentials.dig(:bridge, :project_key)
  end
end
