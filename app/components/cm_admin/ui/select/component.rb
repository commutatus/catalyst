module CmAdmin
  module UI
    module Select
      class Component < CmAdmin::ApplicationComponent
        PILLS_PLACEMENTS = %i[toggle menu].freeze

        def initialize(name: nil, options: [], value: nil, placeholder: "Select…", multiple: false,
          pills_placement: :toggle, toggle_class: "field-control", include_blank: false, clearable: true, **attrs)
          @name = name
          @options = options.map { |option| option.is_a?(Array) ? option : [option, option] }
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

        def option_html_attrs(option_attrs, value)
          attrs = (option_attrs || {}).deep_dup
          data = {bs_value: value}
          nested = attrs.delete(:data)
          data.merge!(nested) if nested.is_a?(Hash)
          attrs.keys.grep(/\Adata-/).each do |key|
            data[key.delete_prefix("data-").dasherize.to_sym] = attrs.delete(key)
          end
          data.each { |key, val| attrs["data-#{key.to_s.dasherize}"] = val }
          attrs
        end

        def selected?(value) = @values.include?(value.to_s)

        def selected_options = @options.select { |_label, value| selected?(value) }

        def pills_in?(placement) = @multiple && @pills_placement == placement

        def pills
          tag.span(class: "cm-combobox-pills") do
            safe_join(selected_options.map do |label, value|
              tag.span(class: "cm-combobox-pill", data: {bs_value: value}) do
                safe_join([label, tag.span("×", class: "cm-combobox-pill-remove")])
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
