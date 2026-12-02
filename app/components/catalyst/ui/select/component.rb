module Catalyst
  module UI
    module Select
      class Component < Catalyst::ApplicationComponent
        PILLS_PLACEMENTS = %i[toggle menu].freeze

        def initialize(name: nil, options: [], value: nil, placeholder: "Select…", multiple: false,
          pills_placement: :toggle, toggle_class: "field-control", include_blank: false, clearable: true, **attrs)
          @name = name
          @options = options.map { |option| normalize_option(option) }
          @values = Array(value).map(&:to_s)
          @placeholder = placeholder
          @multiple = multiple
          @include_blank = include_blank
          @clearable = clearable
          @pills_placement = validate_inclusion!(:pills_placement, pills_placement, PILLS_PLACEMENTS)
          @toggle_class = toggle_class
          @attrs = attrs
        end

        private

        def normalize_option(option)
          return [option, option.to_s] unless option.is_a?(Array)
          return option if option.size < 2

          label, value, *option_attrs = option
          [label, value.to_s, *option_attrs]
        end

        def remote?
          (@attrs[:data] || {}).keys.any? { |key| key.to_s.tr("_", "-") == "select-fetch-url-value" }
        end

        def selected?(value) = @values.include?(value.to_s)

        def selected_options = @options.select { |_label, value| selected?(value) }

        def toggle_text
          return "#{selected_options.size} selected" if @multiple && selected_options.size > 1

          selected_options.first&.first || @placeholder
        end

        def pills_in?(placement) = @multiple && @pills_placement == placement

        def pills
          tag.span(class: "ct-combobox-pills") do
            safe_join(selected_options.map do |label, value|
              tag.span(class: "ct-combobox-pill", data: {bs_value: value}) do
                safe_join([label, tag.span("×", class: "ct-combobox-pill-remove")])
              end
            end)
          end
        end

        def toggle_attributes
          @attrs.merge(
            type: "button",
            value: @values.join(","),
            class: class_names("combobox-toggle", @toggle_class, @attrs[:class]),
            data: (@attrs[:data] || {}).merge(bs_toggle: "combobox", bs_search: true, bs_placeholder: @placeholder, bs_multiple: @multiple,
              bs_strategy: "fixed", bs_boundary: "viewport")
          )
        end
      end
    end
  end
end
