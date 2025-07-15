module CmAdmin
  class RequestsController < ResourceController
    # Include any helper modules that contain your custom helper methods
    helper CmAdmin::CustomHelper
    
    # Add the options action to handle dependent field requests
    def options
      respond_to do |format|
        format.json do
          helper_method = request.headers['X-CM-Helper-Method']
          parent_field = params[:parent_field]
          parent_value = params[:parent_value]
          
          # Log the incoming request for debugging
          Rails.logger.info "Options request received: Helper method: #{helper_method}, Parent field: #{parent_field}, Parent value: #{parent_value}"
          
          # Try to find the helper method in various places
          options = []
          
          if helper_method.present?
            # First try in the application's view context where helpers are available
            if view_context.respond_to?(helper_method)
              options = view_context.send(helper_method, parent_field, parent_value)
            # Then try in the controller itself
            elsif respond_to?(helper_method, true)
              options = send(helper_method, parent_field, parent_value)
            else
              Rails.logger.warn "Helper method not found: #{helper_method}"
            end
          end
          
          render json: options
        end
      end
    end
  end
end
