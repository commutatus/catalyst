module CmAdmin
  module Models
    class Step
      attr_reader :name, :entities

      def initialize(name, current_action, cm_model)
        raise ArgumentError, 'Step name cannot be blank' if name.blank?

        @name = name
        @entities = []
        @current_action = current_action
        @cm_model = cm_model
      end

      def cm_section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, dynamic_fields: nil, &)
        @entities << CmAdmin::Models::Section.new(section_name, @current_action, @cm_model, display_if, html_attrs,
                                                  col_size, partial, dynamic_fields, &)
      end
    end
  end
end
