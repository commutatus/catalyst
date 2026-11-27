module Catalyst
  module Actions
    module Requests
      class Options < Base
        def call
          respond(json: {json: options})
        end

        private

        def options
          @options ||= begin
            value = []
            if helper_method.present?
              if controller.view_context.respond_to?(helper_method)
                value = controller.view_context.send(helper_method, parent_field, parent_value)
              elsif controller.respond_to?(helper_method, true)
                value = controller.send(helper_method, parent_field, parent_value)
              else
                Rails.logger.warn "Helper method not found: #{helper_method}"
              end
            end
            value
          end
        end

        def helper_method = request.headers["X-CT-Helper-Method"]

        def parent_field = params[:parent_field]

        def parent_value = params[:parent_value]
      end
    end
  end
end
