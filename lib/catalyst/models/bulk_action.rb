require_relative "actions/blocks"

module Catalyst
  module Models
    class BulkAction < Action
      attr_accessor :modal_configuration, :success_message, :error_message

      def initialize(attributes = {}, &block)
        super
        self.icon_name ||= "fa fa-layer-group"
        self.verb = :post
      end
    end
  end
end
