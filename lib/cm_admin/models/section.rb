module CmAdmin
  module Models
    class Section
      # Description
      # A section is like a container which holds a list of fields or form fields
      # These list of fields are iterated and displayed on show/new/edit page.
      # It also contains rows, which contains sections and fields.

      attr_accessor :section_name, :section_fields, :display_if, :current_action, :cm_model, :parent_section,
                    :nested_table_fields, :rows, :col_size, :current_nested_field, :nested_sections, :html_attrs,
                    :partial, :dynamic_fields

      def initialize(section_name, current_action, ar_model, display_if, html_attrs, col_size, partial = nil, dynamic_fields = nil, &block)
        @section_fields = []
        @rows = []
        @nested_table_fields = []
        @col_size = col_size
        @section_name = section_name.presence
        @current_action = current_action
        @ar_model = ar_model
        @html_attrs = html_attrs || {}
        @display_if = display_if || ->(arg) { true }
        @current_nested_field = nil
        @nested_sections = []
        @parent_section = nil
        @partial = partial || nil
        @dynamic_fields = dynamic_fields.presence
        instance_eval(&block)
      end

      def field(field_name, options = {})
        if @current_nested_field
          association_name = @current_nested_field.field_name.to_s
          association_reflection = @ar_model.reflect_on_association(association_name.to_sym) if @ar_model.respond_to?(:reflect_on_association)
          
          ar_model = association_reflection&.klass || association_name.classify.constantize
          @current_nested_field.fields << CmAdmin::Models::Field.new(field_name, options, ar_model)
        else
          field_obj = CmAdmin::Models::Field.new(field_name, options, @ar_model)
          @section_fields << { type: :field, object: field_obj }
        end
      end

      def alert_box(options = {})
        alert_obj = CmAdmin::Models::Alert.new(options)
        @section_fields << { type: :field, object: alert_obj }
      end

      def form_field(field_name, options = {}, arg = nil)
        if @current_nested_field
          association_name = @current_nested_field.field_name.to_s
          association_reflection = @ar_model.reflect_on_association(association_name.to_sym) if @ar_model.respond_to?(:reflect_on_association)
          byebug if association_name == 'guarantors'
          ar_model = association_reflection&.klass || association_name.classify.constantize
          @current_nested_field.fields << CmAdmin::Models::FormField.new(field_name:, input_type: options[:input_type], attributes: options,
                                                                                                     ar_model: ar_model)
        else
          form_field_obj = CmAdmin::Models::FormField.new(field_name:, input_type: options[:input_type], attributes: options,
                                                                                                     ar_model: @ar_model)
          @section_fields << { type: :field, object: form_field_obj }
        end
      end

      def nested_form_field(field_name, options = {}, &block)
        nested_field = CmAdmin::Models::NestedField.new(field_name, options)
        if nested_field.parent_field
          @current_nested_field.associated_fields << nested_field
        else
          @nested_table_fields << nested_field
          @section_fields << { type: :nested_field, object: nested_field }
        end
        previous_nested_field = @current_nested_field
        @current_nested_field = nested_field
        yield
        @current_nested_field = previous_nested_field
      end

      def row(display_if: nil, html_attrs: nil, &block)
        @rows ||= []
        @rows << CmAdmin::Models::Row.new(@current_action, @ar_model, display_if, html_attrs, &block)
      end

      def nested_form_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, &block)
        nested_section = CmAdmin::Models::Section.new(section_name, @current_action, @ar_model, display_if, html_attrs, col_size, partial, &block)
        nested_section.parent_section = self
        @nested_sections ||= []
        @nested_sections << nested_section
        @section_fields << { type: :nested_section, object: nested_section }
      end
    end
  end
end
