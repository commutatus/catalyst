module Catalyst
  module Models
    module Utils
      # Copies each option onto the matching writer. Used by the field models, which
      # treat a nil option as "not given" and keep their default.
      module AssignOptions
        private

        def assign_options(attributes)
          attributes.each do |key, value|
            send(:"#{key}=", value) unless value.nil?
          end
        end
      end
    end
  end
end
