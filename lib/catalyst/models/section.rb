module Catalyst
  module Models
    class Section
      include ReusableBlocks

      # Description
      # A section is like a container which holds a list of fields or form fields
      # These list of fields are iterated and displayed on show/new/edit page.
      # It also contains rows, which contains sections and fields.

      attr_accessor :section_name, :section_fields, :display_if, :current_action, :ct_model, :parent_section,
        :nested_table_fields, :rows, :col_size, :current_nested_field, :nested_sections, :html_attrs,
        :partial, :widgets, :dynamic, :dynamic_block

      def initialize(section_name, current_action, ct_model, display_if, html_attrs, col_size, partial = nil, dynamic: false, &block)
        @section_fields = []
        @rows = []
        @widgets = []
        @nested_table_fields = []
        @col_size = col_size
        @section_name = section_name.presence
        @current_action = current_action
        @ct_model = ct_model
        @html_attrs = html_attrs || {}
        @display_if = display_if || ->(_arg) { true }
        @current_nested_field = nil
        @nested_sections = []
        @parent_section = nil
        @partial = partial || nil
        @dynamic = DynamicOption.validate!(dynamic)
        if dynamic?
          @dynamic_block = block
        elsif block
          instance_eval(&block)
        end
      end

      def ar_model = @ct_model&.ar_model

      def dynamic? = dynamic.present?

      # A dynamic section declares its fields on a copy, because the section itself is DSL config shared by every
      # request. When a `dynamic:` proc returns false, the block runs once without a record and that copy is reused.
      def evaluate(record, associated_record = nil)
        return self unless dynamic? && dynamic_block

        if DynamicOption.enabled?(dynamic, record, associated_record)
          build_copy(record, associated_record)
        else
          @static_copy ||= build_copy(nil, nil)
        end
      end

      def field(field_name, options = {})
        options[:ar_model] = @ct_model&.ar_model unless options.key?(:ar_model)
        if @current_nested_field
          @current_nested_field.fields << Catalyst::Models::Field.new(field_name, options)
        else
          field_obj = Catalyst::Models::Field.new(field_name, options)
          @section_fields << {type: :field, object: field_obj}
        end
      end

      def alert_box(options = {})
        alert_obj = Catalyst::Models::Alert.new(options)
        @section_fields << {type: :field, object: alert_obj}
      end

      def chart(field_name, options = {}, &)
        @widgets << Catalyst::Models::Chart.new(field_name, options, &)
      end

      def metric_card(field_name, options = {}, &)
        @widgets << Catalyst::Models::MetricCard.new(field_name, options, &)
      end

      def table(source_method, options = {}, &)
        options[:ar_model] = @ct_model&.ar_model unless options.key?(:ar_model)
        @widgets << Catalyst::Models::Table.new(source_method, @current_action.name, options, &)
      end

      def form_field(field_name, options = {}, _arg = nil)
        options[:ar_model] = @ct_model&.ar_model unless options.key?(:ar_model)
        if @current_nested_field
          @current_nested_field.fields << Catalyst::Models::FormField.new(field_name, options[:input_type], options)
        else
          form_field_obj = Catalyst::Models::FormField.new(field_name, options[:input_type], options)
          @section_fields << {type: :field, object: form_field_obj}
        end
      end

      def nested_form_field(field_name, options = {}, &)
        nested_field = Catalyst::Models::NestedField.new(field_name, options)
        if nested_field.parent_field
          @current_nested_field.associated_fields << nested_field
        else
          @nested_table_fields << nested_field
          @section_fields << {type: :nested_field, object: nested_field}
        end
        previous_nested_field = @current_nested_field
        @current_nested_field = nested_field
        yield
        @current_nested_field = previous_nested_field
      end

      def row(display_if: nil, html_attrs: nil, &)
        @rows ||= []
        @rows << Catalyst::Models::Row.new(@current_action, @ct_model, display_if, html_attrs, &)
      end

      def nested_form_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, &)
        nested_section = Catalyst::Models::Section.new(section_name, @current_action, @ct_model, display_if, html_attrs, col_size, partial, &)
        nested_section.parent_section = self
        @nested_sections ||= []
        @nested_sections << nested_section
        @section_fields << {type: :nested_section, object: nested_section}
      end

      private

      def build_copy(record, associated_record)
        dup.tap do |copy|
          copy.section_fields = []
          copy.widgets = []
          copy.rows = []
          copy.nested_table_fields = []
          copy.nested_sections = []
          copy.dynamic = false
          copy.instance_exec(record, associated_record, &dynamic_block)
        end
      end
    end
  end
end
