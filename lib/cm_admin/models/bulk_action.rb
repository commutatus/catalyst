require_relative 'actions/blocks'

module CmAdmin
  module Models
    class BulkAction < Action
      attr_accessor :modal_configuration

      def initialize(attributes = {}, &block)
        super
        self.icon_name ||= 'fa fa-layer-group' 
        self.verb = :post
      end
    end
  end
end