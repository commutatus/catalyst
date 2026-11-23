module Catalyst
  module Actions
    class New < Base
      def call
        prepare_resource(ar_model.new)
        render_page { {html: {render: "/catalyst/main/#{controller.action_name}"}} }
      end
    end
  end
end
