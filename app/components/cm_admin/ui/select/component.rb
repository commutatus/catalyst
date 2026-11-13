module CmAdmin
  module UI
    module Select
      class Component < CmAdmin::ApplicationComponent
        def initialize(name:, options: [], value: nil, placeholder: "Select…", multiple: false, **attrs)
          @name = name
          @options = options.map { |option| option.is_a?(Array) ? option : [option, option] }
          @values = Array(value).map(&:to_s)
          @placeholder = placeholder
          @multiple = multiple
          @attrs = attrs
        end

        private

        def selected?(value) = @values.include?(value.to_s)

        def selected_options = @options.select { |_label, value| selected?(value) }

        def toggle_attributes
          @attrs.merge(
            type: "button",
            value: @values.join(","),
            class: class_names("field-control combobox-toggle", @attrs[:class]),
            data: (@attrs[:data] || {}).merge(bs_toggle: "combobox", bs_search: true, bs_placeholder: @placeholder, bs_multiple: @multiple,
              bs_strategy: "fixed", bs_boundary: "viewport")
          )
        end
      end
    end
  end
end
