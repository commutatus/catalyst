module Catalyst::Api
  class ApiController < ::ActionController::Base
    protect_from_forgery with: :exception

    rate_limit to: 300, within: 1.minute

    layout "catalyst"

    def render_success(data, status: :ok)
      render json: {data:, errors: nil}, status: status
    end

    def render_error(errors, status: :unprocessable_entity)
      render json: {data: nil, errors:}, status: status
    end

    protected

    def format_contract_errors(errors_hash)
      ::Catalyst::Api::ContractErrorFormatter.format_contract_errors(errors_hash)
    end
  end
end
