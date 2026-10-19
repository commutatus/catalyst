module CmAdmin
  module Models
    module Utils
      module Associations
        extend ActiveSupport::Concern

        def validation_for_association
          return unless field_type.to_s == "association"

          raise ArgumentError, 'Expected association_name and association_type to be present' if association_name.nil? || association_type.nil?

          if association_type.to_s == 'polymorphic'
            unless field_name.is_a?(Array)
              raise ArgumentError,
                    "Expected field_name - #{field_name} - to be an array of hash. Eg, [{table_name_1: 'column_name_1'}, {table_name_2: 'column_name_2'}]"
            end

            field_name.each do |element|
              unless element.is_a?(Hash)
                raise ArgumentError,
                      "Expected element #{element} to be a hash. Eg, [{table_name_1: 'column_name_1'}, {table_name_2: 'column_name_2'}]"
              end
            end
          elsif %w[belongs_to has_one].include? association_type.to_s
            unless field_name.is_a?(Symbol) || field_name.is_a?(String)
              raise ArgumentError,
                    "Expected field_name - #{field_name} to be a String or Symbol"
            end
          end
        end
      end
    end
  end
end
