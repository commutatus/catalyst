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
          Catalyst::TitleCase.fix_acronyms(label.to_s)
        end
      end
    end
  end
end
