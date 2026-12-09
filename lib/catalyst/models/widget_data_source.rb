module Catalyst
  module Models
    # A widget's data comes from a block or a method named by `field_name`.
    module WidgetDataSource
      def self.included(base)
        base.attr_accessor :data_block
      end

      def data_source
        data_block || field_name
      end
    end
  end
end
