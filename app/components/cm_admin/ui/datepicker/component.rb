module CmAdmin
  module UI
    module Datepicker
      class Component < CmAdmin::ApplicationComponent
        MODES = %i[date datetime].freeze

        def initialize(mode:, name:, value: nil, input: {})
          @mode = validate_inclusion!(:mode, mode, MODES)
          @name = name
          @value = value
          @input = input
        end

        def input_attributes
          attrs = @input.dup
          data = (attrs.delete(:data) || {}).merge(datepicker_target: "input")
          attrs.merge(type: "text", autocomplete: "off", data:)
        end

        def value_attributes
          {
            type: "hidden",
            name: @name,
            value: @value,
            disabled: @input[:disabled],
            data: {datepicker_target: "value"}
          }
        end

        def clear_button_attributes
          {
            type: "button",
            class: class_names("datepicker-clear-btn", hidden: @value.blank?),
            data: {datepicker_target: "clearBtn", action: "datepicker#clear"}
          }
        end
      end
    end
  end
end
