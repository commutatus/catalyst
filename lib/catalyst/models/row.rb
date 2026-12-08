module Catalyst
  module Models
    class Row
      include ReusableBlocks

      # Description
      # A row is like a container which holds a list of form_field or section.
      # These list of fields or section are iterated and displayed on new/edit page.
      # A row is like a wrapper on the HTML, which adds a div element 'row' class from bootstrap.

      attr_accessor :sections, :display_if, :row_fields, :widgets, :html_attrs

      def initialize(current_action, ct_model, display_if, html_attrs, dynamic_sections: false, &)
        @sections = []
        @row_fields = []
        @widgets = []
        @display_if = display_if || ->(_arg) { true }
        @html_attrs = html_attrs || {}
        @current_action = current_action
        @ct_model = ct_model
        @dynamic_sections = dynamic_sections
        instance_eval(&)
      end

      def ar_model = @ct_model&.ar_model

      def form_field(field_name, options = {}, _arg = nil)
        options[:ar_model] = @ct_model&.ar_model unless options.key?(:ar_model)
        if @current_action.is_nested_field
          @nested_table_fields[@current_action.nested_table_name] ||= []
          @nested_table_fields[@current_action.nested_table_name] << Catalyst::Models::FormField.new(field_name, options[:input_type], options)
        else
          @row_fields << Catalyst::Models::FormField.new(field_name, options[:input_type], options)
        end
      end

      def field(field_name, options = {})
        options[:ar_model] = @ct_model&.ar_model unless options.key?(:ar_model)
        if @current_nested_field
          @current_nested_field.fields << Catalyst::Models::Field.new(field_name, options)
        else
          @row_fields << Catalyst::Models::Field.new(field_name, options)
        end
      end

      def alert(options = {})
        @widgets << Catalyst::Models::Alert.new(options)
      end

      def chart(field_name, options = {}, &)
        @widgets << Catalyst::Models::Chart.new(field_name, options, &)
      end

      def metric_card(field_name, options = {}, &)
        @widgets << Catalyst::Models::MetricCard.new(field_name, options, &)
      end

      def section(section_name, col_size: nil, display_if: nil, html_attrs: nil, partial: nil, dynamic: false, &)
        @sections << Catalyst::Models::Section.new(section_name, @current_action, @ct_model, display_if, html_attrs, col_size, partial,
          dynamic: @dynamic_sections || dynamic, &)
      end

      # This method is deprecated. Use section instead.
      def show_section(section_name, col_size: nil, display_if: nil, html_attrs: nil, partial: nil, &)
        section(section_name, col_size: col_size, display_if: display_if, html_attrs: html_attrs, partial: partial, &)
      end

      def nested_form_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, &)
        nested_section = Catalyst::Models::Section.new(section_name, @current_action, @ct_model, display_if, html_attrs, col_size, partial, &)
        nested_section.parent_section = self
        @row_fields << nested_section
      end
    end
  end
end
