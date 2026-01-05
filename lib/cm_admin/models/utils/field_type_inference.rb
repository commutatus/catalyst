module CmAdmin
  module Models
    module Utils
      module FieldTypeInference
        DATABASE_TYPE_MAPPING = {
          # Date/Time types
          [:date] => :date,
          [:datetime, :timestamp, :timestamptz, :time] => :datetime,
          
          # Boolean types
          [:boolean] => :boolean,
          
          # Numeric types - Integer
          [:integer, :bigint, :smallint, :tinyint] => :integer,
          
          # Numeric types - Decimal
          [:decimal, :numeric, :float, :real, :double, :money] => :decimal,
          
          # String types
          [:string, :varchar, :char, :tinytext, :uuid] => :string,
          
          # Text types
          [:text, :longtext, :mediumtext, :json, :jsonb] => :text,
          
          # Binary types
          [:binary, :blob, :longblob, :mediumblob, :tinyblob] => :string
        }.freeze

        class << self
          def infer_field_type(ar_model, field_name)
            return :string unless ar_model.respond_to?(:columns_hash)
            
            column = ar_model.columns_hash[field_name.to_s]
            return :string unless column
            
            case
            when ar_model.defined_enums.key?(field_name.to_s)
              :enum
            when field_name.to_s.end_with?('_cents') || field_name.to_s.include?('price') || field_name.to_s.include?('amount')
              :money
            else
              find_mapped_type(DATABASE_TYPE_MAPPING, column.type) || :string
            end
          end

          private

          def find_mapped_type(mapping_hash, column_type)
            mapping_hash.each do |types_array, mapped_type|
              return mapped_type if types_array.include?(column_type)
            end
            nil
          end
        end
      end
    end
  end
end
