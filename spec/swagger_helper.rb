require 'rswag/specs'

RSpec.configure do |config|
  config.openapi_root = Rails.root.join('swagger').to_s

  config.openapi_specs = {
    'v1/swagger.yaml' => {
      openapi: '3.0.1',
      info: {
        title: 'CM Admin API',
        version: 'v1'
      },
      components: {
        schemas: {
          ErrorResponse: {
            type: :object,
            properties: {
              data: { type: :string, nullable: true },
              errors: { type: :string }
            }
          }
        }
      },
      paths: {}
    }
  }

  config.openapi_format = :yaml
end
