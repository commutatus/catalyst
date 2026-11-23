module Catalyst
  module Actions
    class History < Base
      def call
        prepare_resource(fetch_record_from_show_scope)
        respond(html: {render: "/catalyst/main/history"})
      end
    end
  end
end
