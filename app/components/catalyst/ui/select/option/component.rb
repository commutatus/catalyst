module Catalyst
  module UI
    module Select
      module Option
        class Component < Catalyst::ApplicationComponent
          def initialize(label: nil, value: "", multiple: false, selected: false, badge_class: nil, **attrs)
            @label = label
            @multiple = multiple
            @selected = selected
            @badge_class = badge_class.presence
            @attrs = normalized_attrs(attrs, value)
          end

          private

          def normalized_attrs(attrs, value)
            attrs = attrs.deep_dup
            data = {bs_value: value.to_s}
            nested = attrs.delete(:data)
            data.merge!(nested) if nested.is_a?(Hash)
            attrs.keys.grep(/\Adata-/).each do |key|
              data[key.delete_prefix("data-").dasherize.to_sym] = attrs.delete(key)
            end
            data.each { |key, val| attrs["data-#{key.to_s.dasherize}"] = val }
            attrs
          end
        end
      end
    end
  end
end
