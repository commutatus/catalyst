module CmAdmin
  module Models
    module Utils
      module ColumnTypeMapper
        extend ActiveSupport::Concern

        # Mapping from ActiveRecord column types to Field types (for Field and Column classes)
        FIELD_TYPE_MAPPING = {
          string: :string,
          text: :text,
          integer: :integer,
          bigint: :integer,
          float: :decimal,
          decimal: :decimal,
          boolean: :boolean,
          date: :date,
          datetime: :datetime,
          time: :datetime,
          timestamp: :datetime,
          binary: :attachment,
          blob: :image
        }.freeze

        # Mapping from ActiveRecord column types to Input types (for FormField class)
        INPUT_TYPE_MAPPING = {
          string: :string,
          text: :text,
          integer: :integer,
          bigint: :integer,
          float: :decimal,
          decimal: :decimal,
          boolean: :switch,
          date: :date,
          datetime: :date_time,
          time: :date_time,
          timestamp: :date_time
        }.freeze

        class_methods do
          def field_type_from_column(column_type)
            FIELD_TYPE_MAPPING[column_type.to_sym] || :string
          end

          def input_type_from_column(column_type)
            INPUT_TYPE_MAPPING[column_type.to_sym] || :string
          end
        end

        def infer_field_type_from_model(ar_model, field_name)
          return nil unless ar_model&.columns_hash&.key?(field_name.to_s)

          column = ar_model.columns_hash[field_name.to_s]
          self.class.field_type_from_column(column.type)
        end

        def infer_input_type_from_model(ar_model, field_name)
          return nil unless ar_model&.columns_hash&.key?(field_name.to_s)

          column = ar_model.columns_hash[field_name.to_s]
          self.class.input_type_from_column(column.type)
        end
      end
    end
  end
end
