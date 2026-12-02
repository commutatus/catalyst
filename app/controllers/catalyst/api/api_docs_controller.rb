module Catalyst::Api
  class ApiDocsController < ApiController
    def swagger_v1
      swagger_path = Rails.root.join("swagger", "v1", "swagger.yaml")
      render plain: File.read(swagger_path), content_type: "application/yaml"
    end
  end
end
