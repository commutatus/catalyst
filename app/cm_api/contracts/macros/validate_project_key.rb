Dry::Validation.register_macro(:validate_project_key) do
  key.failure('invalid project key') unless value == Rails.application.credentials.dig(:bridge, :project_key)
end
