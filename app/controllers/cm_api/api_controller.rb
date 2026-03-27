module CmApi
  class ApiController < ::ActionController::Base
    layout 'cm_admin'

    def render_success(data, status: :ok)
      render json: { data:, errors: nil }, status: status
    end

    def render_error(errors, status: :unprocessable_entity)
      render json: { data: nil, errors: }, status: status
    end
  end
end
