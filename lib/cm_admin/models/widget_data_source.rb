module CmAdmin
  module Models
    # Where a chart or metric card gets its data: a block, or the name of a method.
    # Both work on dashboards and on show pages.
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
