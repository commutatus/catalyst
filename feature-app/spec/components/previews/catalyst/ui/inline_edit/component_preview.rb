module Catalyst
  module UI
    module InlineEdit
      # Saving needs a real record, so these previews show the markup and the hover and menu states only.
      class ComponentPreview < ViewComponent::Preview
        def input
          render Component.new(**base_args, type: :input, label: "Name", display: "Alpha Onboarding Form",
            saved_value: "Alpha Onboarding Form")
        end

        def number_input
          render Component.new(**base_args, type: :input, input_type: :number, step: 1, label: "Age", display: "35",
            saved_value: "35")
        end

        def textarea
          render Component.new(**base_args, type: :textarea, label: "Description", display: "First line\nSecond line",
            saved_value: "First line\nSecond line")
        end

        def empty_input
          render Component.new(**base_args, type: :input, label: "Description",
            display: helpers_placeholder("description"), saved_value: "")
        end

        def dropdown
          render Component.new(**base_args, type: :dropdown, label: "Status", display: "Draft", saved_value: "draft",
            options: [
              {value: "draft", label: "Draft", selected: true},
              {value: "published", label: "Published", selected: false},
              {value: "archived", label: "Archived", selected: false}
            ])
        end

        def toggle
          render Component.new(**base_args, type: :toggle, label: "Is featured", display: "Yes", saved_value: "true")
        end

        private

        def base_args
          {url: "/catalyst/demo_forms/1", field_name: "name", model_name: "DemoForm", action_name: "index",
           param_key: "demo_form"}
        end

        def helpers_placeholder(field)
          ActionController::Base.helpers.safe_join([
            ActionController::Base.helpers.tag.span("—", class: "inline-edit__empty"),
            ActionController::Base.helpers.tag.span("+ Add #{field}", class: "inline-edit__add")
          ])
        end
      end
    end
  end
end
