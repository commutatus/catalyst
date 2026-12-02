module Catalyst
  module UI
    module Datepicker
      class Component < Catalyst::ApplicationComponent
        MODES = %i[date datetime date_range].freeze

        def initialize(mode:, name: nil, value: nil, visible_input_attrs: {}, hidden_input_attrs: {}, clearable: true)
          @mode = validate_inclusion!(:mode, mode, MODES)
          @name = name
          @value = value
          @visible_input_attrs = visible_input_attrs
          @hidden_input_attrs = hidden_input_attrs
          @clearable = clearable
        end

        def visible_input_attributes
          attrs = @visible_input_attrs.dup
          data = (attrs.delete(:data) || {}).merge(datepicker_target: "input")
          attrs.merge(type: "text", autocomplete: "off", data:)
        end

        def hidden_input_attributes
          attrs = @hidden_input_attrs.dup
          data = (attrs.delete(:data) || {}).merge(datepicker_target: "value")
          attrs.merge(type: "hidden", name: @name, value: @value,
            disabled: @visible_input_attrs[:disabled], data:)
        end

        def clear_button_attributes
          {
            type: "button",
            class: class_names("datepicker-clear-btn", hidden: @value.blank?),
            disabled: @visible_input_attrs[:disabled],
            data: {datepicker_target: "clearBtn", action: "datepicker#clear"}
          }
        end
      end
    end
  end
end
