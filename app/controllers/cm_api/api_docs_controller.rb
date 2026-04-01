module CmApi
  class ApiDocsController < ApiController
    def swagger_v1
      swagger_file_path = Rails.root.join('swagger', 'v1', 'swagger.yaml')

      unless File.exist?(swagger_file_path)
        return render plain: 'Swagger spec not found', status: :not_found, content_type: 'text/plain'
      end

      render plain: File.read(swagger_file_path), content_type: 'application/yaml'
    end
  end
end
