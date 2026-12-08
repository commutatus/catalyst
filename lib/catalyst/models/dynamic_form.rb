module Catalyst
  module Models
    # Runs the block of a dynamic new/edit action for one record and collects the rows and sections it declares.
    # The action's DSL config is shared by every request, so each evaluation builds its own entities.
    class DynamicForm
      include ReusableBlocks

      def initialize(action, ct_model, dynamic_sections:)
        @action = action
        @ct_model = ct_model
        @dynamic_sections = dynamic_sections
      end

      def ar_model = @ct_model&.ar_model

      def evaluate(record, associated_record)
        @entities = []
        instance_exec(record, associated_record, &@action.form_block)
        @entities
      end

      def section(section_name, display_if: nil, col_size: nil, html_attrs: nil, partial: nil, dynamic: false, &)
        @entities << Catalyst::Models::Section.new(section_name, @action, @ct_model, display_if, html_attrs, col_size, partial,
          dynamic: @dynamic_sections || dynamic, &)
      end

      def row(display_if: nil, html_attrs: nil, &)
        @entities << Catalyst::Models::Row.new(@action, @ct_model, display_if, html_attrs, dynamic_sections: @dynamic_sections, &)
      end

      def step(*)
        raise ArgumentError, "step can't be used in a dynamic #{@action.name} form"
      end
    end
  end
end
