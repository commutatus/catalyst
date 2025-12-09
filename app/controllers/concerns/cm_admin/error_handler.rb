module CmAdmin
  module ErrorHandler
    extend ActiveSupport::Concern

    # Define custom exception for unauthorized access (403)
    class UnauthorizedError < StandardError; end

    included do
      # Error handling - Captures errors and displays custom error pages
      # See ERROR_HANDLING.md for detailed documentation
      #
      # 500 errors: Only caught in production to allow debugging in development
      # 403 errors: Unauthorized access (use CmAdmin::ErrorHandler::UnauthorizedError)
      # 404 errors: Record not found or routing errors
      # 422 errors: Invalid authenticity token or record validation failures
      #
      # To add custom error handlers:
      #   rescue_from YourException, with: :your_handler_method
      #
      # To integrate error tracking (Sentry, Rollbar, etc.):
      #   Customize the log_error method below
      rescue_from StandardError, with: :handle_internal_server_error
      rescue_from Pundit::NotAuthorizedError, with: :handle_unauthorized
      rescue_from ActiveRecord::RecordNotFound, with: :handle_not_found
      rescue_from ActionController::RoutingError, with: :handle_not_found
      rescue_from ActionController::InvalidAuthenticityToken, with: :handle_unprocessable_entity
      rescue_from ActiveRecord::RecordInvalid, with: :handle_unprocessable_entity
    end

    def unauthorized_access
      render_error_page(403, 'error_403')
    end

    private

    def handle_internal_server_error(exception)
      log_error(exception)
      render_error_page(500, 'error_500')
    end

    def handle_not_found(exception)
      byebug
      log_error(exception)
      render_error_page(404, 'error_404')
    end

    def handle_unprocessable_entity(exception)
      log_error(exception)
      render_error_page(422, 'error_422')
    end

    def handle_unauthorized(exception)
      log_error(exception)
      render_error_page(403, 'error_403')
    end

    def render_error_page(status, template)
      respond_to do |format|
        format.html { render template: "cm_admin/static/#{template}", status: status, layout: 'cm_admin' }
        format.json { render json: { error: status }, status: status }
      end
    end

    def log_error(exception)
      Rails.logger.error "Error: #{exception.class} - #{exception.message}"
      Rails.logger.error exception.backtrace.join("\n") if exception.backtrace
    end
  end
end
