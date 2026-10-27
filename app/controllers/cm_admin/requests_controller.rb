module CmAdmin
  class RequestsController < ResourceController
    helper CmAdmin::CustomHelper

    def options
      respond_to do |format|
        format.json do
          helper_method = request.headers["X-CM-Helper-Method"]
          parent_field = params[:parent_field]
          parent_value = params[:parent_value]
          options = []
          if helper_method.present?
            if view_context.respond_to?(helper_method)
              options = view_context.send(helper_method, parent_field, parent_value)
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
