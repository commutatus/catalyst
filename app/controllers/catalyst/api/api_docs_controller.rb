module Catalyst::Api
  class ApiDocsController < Catalyst::ApplicationController
    include Catalyst::RequiresAuthentication

    # Forgery protection blocks Swagger UI's <script> requests.
    skip_forgery_protection

    def ui
      status, headers, body = Rswag::Ui::Engine.call(request.env)
      self.status = status
      response.headers.merge!(headers)
      self.response_body = body
    end

    def swagger_v1
      swagger_path = Rails.root.join("swagger", "v1", "swagger.yaml")
      render plain: File.read(swagger_path), content_type: "application/yaml"
    end
  end
end
