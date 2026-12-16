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
            if helper_method.present? && ::Current.user.try(:ct_role)
              symbol = Catalyst::HelperMethodAllowlist.resolve_for(helper_method, ::Current.user)
              if symbol && controller.view_context.respond_to?(symbol)
                value = controller.view_context.public_send(symbol, parent_field, parent_value)
              else
                Rails.logger.warn "Helper method not allowed: #{helper_method.to_s.truncate(100).inspect}"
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
