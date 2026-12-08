module Catalyst
  module UI
    module Datepicker
      class ComponentPreview < ViewComponent::Preview
        # @param mode select { choices: [date, datetime, date_range] }
        # @param value text
        # @param placeholder text
        def playground(mode: :date, value: "2026-11-23", placeholder: "Select date")
          render Component.new(mode: mode.to_sym, name: "demo[birth_date]", value: value.presence,
            visible_input_attrs: {class: "field-control", placeholder:})
        end
      end
    end
  end
end
