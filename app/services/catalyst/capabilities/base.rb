module Catalyst
  module Capabilities
    class Base
      Filters = Mcp::Filters
      RecordSerializer = Mcp::RecordSerializer
      ToolSchema = Mcp::ToolSchema

      attr_reader :ct_model, :model, :source

      def initialize(ct_model, source: "workflow")
        @ct_model = ct_model
        @model = ct_model.name.constantize
        @source = source
      end

      def call(args = {})
        Catalyst::Authorization.load_permissions
        ::PaperTrail.request.whodunnit = ::Current.user&.id if defined?(::PaperTrail)
        perform(args.transform_keys(&:to_s))
      end
    end
  end
end
