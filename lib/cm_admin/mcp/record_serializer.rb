module CmAdmin
  module Mcp
    class RecordSerializer
      class << self
        # Record → hash of the fields declared on the cm_model for `action_name`
        # (:index for list rows, :show for the full record).
        def fields(record, cm_model, action_name)
          declared = ToolSchema.action_fields(cm_model, action_name)
          if declared.blank?
            return record.serializable_hash.to_h do |key, value|
              [key, cast_value(value, record.class.columns_hash[key]&.type)]
            end
          end

          result = declared.each_with_object({}) do |field, acc|
            key = ToolSchema.field_key(field)
            next if key.blank?

            acc[key.to_s] = field_value(record, field)
          end

          # Always include `id` in MCP responses so consumers can reference
          result["id"] = record.id unless result.key?("id")
          result
        end

        # Full get response: declared fields + friendly_id + nested_fields.
        def show(record, cm_model)
          base_data = fields(record, cm_model, :show)
          if record.respond_to?(:friendly_id) || record.respond_to?(:formatted_id)
            base_data["friendly_id"] =
              record.try(:friendly_id) || record.try(:formatted_id)
          end

          base_data.merge(
            nested_fields: nested_fields_for(cm_model, record)
          )
        end

        private

        def field_value(record, field)
          field_name = field.field_name
          field_type = field.respond_to?(:field_type) ? field.field_type : nil

          value = if field_type.to_s == "association"
            resolve_association_value(field, record)
          else
            record.send(field_name)
          end

          value = value.body.to_s if field_type == :rich_text && value.respond_to?(:body)
          value = attachment_value(value) if field_type.to_s.in?(%w[attachment image])
          cast_value(value, field_type)
        rescue
          nil
        end

        def cast_value(value, type)
          return value if value.nil?

          case type.to_s
          when "decimal" then value.is_a?(Numeric) ? value.to_f : value
          when "string" then value.to_s
          else value
          end
        end

        def attachment_value(value)
          return nil unless value.respond_to?(:attached?) && value.attached?

          if value.is_a?(ActiveStorage::Attached::Many)
            value.map(&:url).join(", ")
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

        def nested_fields_for(cm_model, ar_object)
          result = {}
          Array(cm_model.available_fields[:show]).each do |entity|
            next unless entity.is_a?(::CmAdmin::Models::Section)

            collect_nested_fields(entity, ar_object, result)
          end
          result
        end

        def collect_nested_fields(section, ar_object, result)
          return unless section_visible?(section, ar_object)

          section.section_fields.each do |item|
            case item[:type]
            when :nested_field
              nested = item[:object]
              next unless nested.display_if.call(ar_object)

              result[nested.field_name.to_s] = serialize_nested(nested, ar_object)
            when :nested_section
              collect_nested_fields(item[:object], ar_object, result)
            end
          end
        end

        def serialize_nested(nested_field, ar_object)
          return [] unless ar_object.respond_to?(nested_field.field_name)

          records = Array(ar_object.send(nested_field.field_name))
          attrs = nested_field.fields.map { |f| f.field_name.to_s }
          records.map { |r| record_subset(r, attrs) }
        end

        def section_visible?(section, ar_object)
          section.display_if.respond_to?(:call) ? section.display_if.call(ar_object) : true
        end

        def serialize_record_with_rich_text(record)
          return record.as_json unless record.is_a?(::ActiveRecord::Base)

          base_data = record.as_json
          if record.class.respond_to?(:rich_text_association_names)
            record.class.rich_text_association_names.each do |association_name|
              field_name = association_name.to_s.sub(/^rich_text_/, "")
              if record.respond_to?(field_name)
                rich_text = record.send(field_name)
                base_data[field_name] = rich_text&.body&.to_s
              end
            end
          end
          base_data
        end

        def record_subset(record, attrs)
          return serialize_record_with_rich_text(record) if attrs.empty?

          base_data = attrs.each_with_object({"id" => record.try(:id)}) do |attr, acc|
            next unless record.respond_to?(attr)

            acc[attr] = record.send(attr)
          end

          if record.is_a?(::ActiveRecord::Base) && record.class.respond_to?(:rich_text_association_names)
            record.class.rich_text_association_names.each do |association_name|
              field_name = association_name.to_s.sub(/^rich_text_/, "")
              if record.respond_to?(field_name)
                rich_text = record.send(field_name)
                base_data[field_name] = rich_text&.body&.to_s
              end
            end
          end

          base_data
        end
      end
    end
  end
end
