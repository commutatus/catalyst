module Catalyst
  module Models
    module Utils
      module Helpers
        extend ActiveSupport::Concern

        # Returns the humanized value of the field.
        def humanized_field_value(name, capitalize: false)
          name.to_s.humanize(capitalize:)
        end

        def default_field_name_transformations(label)
          label.to_s.gsub(/\b(id|url)\b/i, &:upcase)
        end
      end
    end
  end
end
