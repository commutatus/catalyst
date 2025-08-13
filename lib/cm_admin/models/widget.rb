module CmAdmin
  module Models
    class Widget
      attr_accessor :name, :display_if, :current_action, :cm_model, :col_size, :html_attrs, :partial, :boxes, :elements, :filters

      def initialize(widget_name, current_action, model, display_if = nil, html_attrs = {}, col_size = 12, partial = nil, &block)
        @name = widget_name
        @display_if = display_if || ->(_arg) { true }
        @current_action = current_action
        @model = model
        @col_size = col_size
        @html_attrs = html_attrs || {}
        @partial = partial || nil
        @boxes = []
        @filters = []
        instance_eval(&block) if block_given?
      end

      def box(name, display_if: nil, col_size: 12, html_attrs: {}, partial: nil, &block)
        @boxes << CmAdmin::Models::Box.new(name, @current_action, @cm_model, display_if, html_attrs, col_size, partial, &block)
      end

      def filter(db_column_name, filter_type, options = {})
        @filters << CmAdmin::Models::Filter.new(db_column_name:, filter_type:, options:)
      end
    end
  end
end
