module Catalyst
  module Actions
    class Edit < Base
      def call
        prepare_resource(fetch_ar_object(reachable_records, params[:id]))
        Catalyst::Authorization.ensure_offered!(action, ar_object)
        render_page { {html: {render: "/catalyst/main/#{controller.action_name}"}} }
      end
    end
  end
end
