module Catalyst
  module Actions
    class Edit < Base
      def call
        prepare_resource(fetch_ar_object(scoped_records_source, params[:id], action_name: controller.action_name))
        render_page { {html: {render: "/catalyst/main/#{controller.action_name}"}} }
      end
    end
  end
end
