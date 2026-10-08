module CmAdmin
  module Mcp
    module Serializers
      module FieldValue
        module_function

        def record_with_fields(record, cm_model, action_name)
          fields = FieldSchema.action_fields(cm_model, action_name)
          return record.serializable_hash.transform_values { |value| normalize_value(value) } if fields.blank?

          result = fields.each_with_object({}) do |field, acc|
            key = FieldSchema.field_key(field)
            next if key.blank?

            acc[key.to_s] = field_value(record, field)
          end

          # Always include `id` in MCP responses so consumers can reference
          result['id'] = record.id unless result.key?('id')
          result
        end

        def field_value(record, field)
          field_name = field.field_name
          field_type = field.respond_to?(:field_type) ? field.field_type : nil

          value = if field_type.to_s == 'association'
                    resolve_association_value(field, record)
                  else
                    record.send(field_name)
                  end

          value = value.body.to_s if field_type == :rich_text && value.respond_to?(:body)
          value = attachment_value(value) if field_type.to_s.in?(%w[attachment image])
          normalize_value(value)
        rescue StandardError
          nil
        end

        def normalize_value(value)
          value.is_a?(BigDecimal) ? value.to_f : value
        end

        def attachment_value(value)
          return nil unless value.respond_to?(:attached?) && value.attached?

          if value.is_a?(ActiveStorage::Attached::Many)
            value.map(&:url).join(', ')
          else
            value.url
          end
        end

        def resolve_association_value(field, record)
          field_name = field.field_name

          return nil unless field.respond_to?(:association_name) && field.association_name.present?

          associated = record.send(field.association_name)
          return nil unless associated

          field_name = polymorphic_field_name(field, associated) if field_name.is_a?(Array)
          return nil if field_name.blank?

          associated.send(field_name)
        end

        def polymorphic_field_name(field, associated_record)
          return nil unless field.field_name.is_a?(Array)

          association_name = associated_record.class.to_s.underscore
          field.field_name.each do |hash|
            return hash[association_name.to_sym] if hash.is_a?(Hash) && hash.key?(association_name.to_sym)
          end
          nil
        end
      end
    end
  end
end
