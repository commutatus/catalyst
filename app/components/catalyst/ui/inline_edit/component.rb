module Catalyst
  module UI
    module InlineEdit
      # Edits one attribute in place. The inline-edit Stimulus controller saves it through the record's update action.
      class Component < Catalyst::ApplicationComponent
        TYPES = %i[input textarea dropdown toggle].freeze
        INPUT_TYPES = %i[text number].freeze

        Option = Struct.new(:value, :label, :selected)

        def initialize(type:, url:, field_name:, model_name:, action_name:, param_key:, label:, display:, saved_value:,
          options: [], input_type: :text, step: nil)
          @type = validate_inclusion!(:type, type.to_sym, TYPES)
          @url = url
          @field_name = field_name
          @model_name = model_name
          @action_name = action_name
          @param_key = param_key
          @label = label
          @display = display
          @saved_value = saved_value
          @input_type = validate_inclusion!(:input_type, input_type.to_sym, INPUT_TYPES)
          @step = step
          @options = options.map { |option| option.is_a?(Option) ? option : Option.new(**option) }
        end

        def root_attributes
          {
            class: "inline-edit inline-edit--#{@type}",
            data: {
              controller: "inline-edit",
              inline_edit_url_value: @url,
              inline_edit_field_value: @field_name,
              inline_edit_model_value: @model_name,
              inline_edit_action_value: @action_name,
              inline_edit_param_value: @param_key,
              inline_edit_type_value: @type,
              inline_edit_label_value: @label,
              inline_edit_saved_value: @saved_value.to_s
            }
          }
        end

        def trigger_attributes
          data = {inline_edit_target: "trigger"}
          aria = {label: "Edit #{@label.downcase}"}
          if menu?
            data.merge!(bs_toggle: "menu", bs_strategy: "fixed", bs_placement: "bottom-start")
            data[:bs_auto_close] = "outside" if toggle?
            aria[:haspopup] = "menu"
            aria[:expanded] = "false"
          else
            data[:action] = "inline-edit#open"
          end
          {data:, aria:}
        end

        def trigger_icon
          menu? ? "fa-solid fa-chevron-down" : "fa-regular fa-pen"
        end

        def input? = @type == :input

        def textarea? = @type == :textarea

        def text_editor? = input? || textarea?

        def dropdown? = @type == :dropdown

        def toggle? = @type == :toggle

        def menu? = !text_editor?

        def checked? = @saved_value.to_s == "true"
      end
    end
  end
end
