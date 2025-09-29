module CmAdmin
  module Models
    class Section
      # Description
      # A section is like a container which holds a list of fields or form fields
      # These list of fields are iterated and displayed on show/new/edit page.
      # It also contains rows, which contains sections and fields.

      attr_accessor :section_name, :section_fields, :display_if, :current_action, :cm_model, :parent_section,
                    :nested_table_fields, :rows, :widgets, :col_size, :current_nested_field, :nested_sections, :html_attrs, :partial

      def initialize(section_name, current_action, cm_model, display_if, html_attrs, col_size, partial, &block) 
        @section_fields = []
        @rows = []
        @widgets = []
        @nested_table_fields = []
        @col_size = col_size
        @section_name = section_name
        @current_action = current_action
        @cm_model = cm_model
        @html_attrs = html_attrs || {}
        @display_if = display_if || ->(arg) { true }
        @current_nested_field = nil
        @nested_sections = []
        @parent_section = nil
        @partial = partial || nil
        instance_eval(&block)
      end

      def field(field_name, options = {})
        if @current_nested_field
          @current_nested_field.fields << CmAdmin::Models::Field.new(field_name, options)
        else
          @section_fields << CmAdmin::Models::Field.new(field_name, options)
        end
      end

      def alert_box(options = {})
        @widgets << CmAdmin::Models::Alert.new(options)
      end

      def chart(field_name, options = {}, &block)
        @widgets << CmAdmin::Models::Chart.new(field_name, options, &block)
      end

      def metric_card(field_name, options = {}, &block)
        @widgets << CmAdmin::Models::MetricCard.new(field_name, options, &block)
      end

      def table(table_name, options = {}, &block)
        @widgets << CmAdmin::Models::Table.new(table_name, @current_action.name, options, &block)
      end

      def form_field(field_name, options = {}, arg = nil)
        if @current_nested_field
          @current_nested_field.fields << CmAdmin::Models::FormField.new(field_name, options[:input_type], options)
        else
          @section_fields << CmAdmin::Models::FormField.new(field_name, options[:input_type], options)
        end
      end

      def nested_form_field(field_name, options = {}, &block)
        # @current_action.is_nested_field = true
        # @current_action.nested_table_name = field_name
        nested_field = CmAdmin::Models::NestedField.new(field_name, options)
        if nested_field.show_serial_numbers.call(@model)
          nested_field.fields << CmAdmin::Models::FormField.new(
            'cm_serial_no',
            '',
            {
              input_type: 'custom_string',
              disabled: ->(_obj) { true },
              label: 'Sl No.',
              placeholder: 'Sl No.',
              header_html_attrs: { 'data-cm-header': 'cm_serial_no' },
            }
          )
        end
        if nested_field.parent_field
          @current_nested_field.associated_fields << nested_field
        else
          @nested_table_fields << nested_field
        end
        @current_nested_field = nested_field
        yield
      end

      def row(display_if: nil, html_attrs: nil, &block)
        @rows ||= []
        @rows << CmAdmin::Models::Row.new(@current_action, @model, display_if, html_attrs, &block)
      end

      def nested_form_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, &block)
        nested_section = CmAdmin::Models::Section.new(section_name, @current_action, @cm_model, display_if, html_attrs, col_size, partial, &block)
        nested_section.parent_section = self
        @nested_sections ||= []
        @nested_sections << nested_section
      end
    end
  end
end
