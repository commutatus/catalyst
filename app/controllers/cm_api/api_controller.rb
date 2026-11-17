module CmApi
  class ApiController < ::ActionController::Base
    rate_limit to: 300, within: 1.minute

    layout "cm_admin"

    def render_success(data, status: :ok)
      render json: {data:, errors: nil}, status: status
    end

    def render_error(errors, status: :unprocessable_entity)
      render json: {data: nil, errors:}, status: status
    end

    protected

    def format_contract_errors(errors_hash)
      lines = []
      errors_hash.each do |key, value|
        Array(value).each do |message|
          lines << "#{key}: #{message}"
        end
      end

      (["Invalid params"] + lines).join("\n")
    end
  end
end
