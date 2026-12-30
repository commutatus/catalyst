module Catalyst
  module Mcp
    class RecordSerializer
      class << self
        # Record → hash of the fields declared on the ct_model for `action_name`
        # (:index for list rows, :show for the full record).
        def fields(record, ct_model, action_name, visible: visible_fields(ct_model, action_name, record))
          result = Array(visible).each_with_object({}) do |field, acc|
            key = ToolSchema.field_key(field)
            next if key.blank?

            acc[key.to_s] = field_value(record, field)
          end

          # Always include `id` in MCP responses so consumers can reference
          result["id"] = record.id unless result.key?("id")
          result
        end

        # An index column's display_if receives the user, as in the table; a show field's receives the record.
        def visible_fields(ct_model, action_name, record = nil)
          subject = (action_name == :index) ? ::Current.user : record
          ToolSchema.action_fields(ct_model, action_name) { |entity| entity.display_if.nil? || entity.display_if.call(subject) }
        end

        def show(record, ct_model)
          base_data = fields(record, ct_model, :show)
          if record.respond_to?(:friendly_id) || record.respond_to?(:formatted_id)
            base_data["friendly_id"] =
              record.try(:friendly_id) || record.try(:formatted_id)
          end

          base_data.merge(
            record_url: ::Catalyst.record_url_for(record),
            nested_fields: nested_fields_for(ct_model, record)
          )
        end

        private

        def field_value(record, field, cast_as: field_type(field))
          cast_value(read_value(record, field), cast_as)
        rescue
          nil
        end

        def field_type(field)
          field.field_type if field.respond_to?(:field_type)
        end

        def read_value(record, field)
          case field_type(field).to_s
          when "association" then resolve_association_value(field, record)
          when "attachment", "image" then attachment_value(record.send(field.field_name))
          when "rich_text"
            value = record.send(field.field_name)
            value.respond_to?(:body) ? value.body.to_s : value
          when "custom" then custom_value(record, field)
          else record.send(field.field_name)
          end
        end

        def custom_value(record, field)
          return record.send(field.export_method) if ToolSchema.custom_export?(field) && record.respond_to?(field.export_method)
          return record.send(field.field_name) if field.helper_method.blank?

          HelperView.text(field.helper_method, record, field.field_name)
        end

        def cast_value(value, type)
          return value if value.nil? || value.is_a?(Array)
          return value.to_hash.transform_values { |v| v.is_a?(BigDecimal) ? v.to_f : v } if value.respond_to?(:to_hash)
          return value.to_f if value.is_a?(BigDecimal)

          case type.to_s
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

          association_name = Catalyst::Model.singular_route_key_for(associated_record.class.name)
          field.field_name.each do |hash|
            return hash[association_name.to_sym] if hash.is_a?(Hash) && hash.key?(association_name.to_sym)
          end
          nil
        end

        def nested_fields_for(ct_model, ar_object)
          Array(ct_model.available_fields[:show]).each_with_object({}) do |entity, result|
            collect_nested_fields(entity, ar_object, result)
          end
        end

        def collect_nested_fields(entity, ar_object, result)
          return if entity.try(:mcp) == false || !visible?(entity, ar_object)

          case entity
          when ::Catalyst::Models::NestedField
            result[entity.field_name.to_s] = serialize_nested(entity, ar_object)
          when ::Catalyst::Models::Section
            children = entity.section_fields.map { |item| item[:object] } + entity.rows
            children.each { |child| collect_nested_fields(child, ar_object, result) }
          when ::Catalyst::Models::Row
            (entity.row_fields + entity.sections).each { |child| collect_nested_fields(child, ar_object, result) }
          end
        end

        def visible?(entity, record)
          display_if = entity.try(:display_if)
          display_if.respond_to?(:call) ? display_if.call(record) : true
        end

        def serialize_nested(nested_field, ar_object)
          return [] unless ar_object.respond_to?(nested_field.field_name)

          records = ar_object.send(nested_field.field_name)
          records = records.preload_associations_lazily.load if records.is_a?(::ActiveRecord::Relation)
          Array(records).map { |record| record_subset(record, nested_field.fields) }
        end

        def record_subset(record, nested_fields)
          fields = nested_fields.select { |field| field.mcp != false && visible?(field, record) }
          attrs = fields.map { |field| field.field_name.to_s }
          base_data = fields.each_with_object({"id" => record.try(:id)}) do |field, acc|
            next unless field_type(field).to_s == "association" || record.respond_to?(field.field_name)

            # A nested field's type is inferred from the parent model, so an untyped integer may be marked as a string.
            acc[ToolSchema.field_key(field)] = field_value(record, field, cast_as: nil)
          end

          if record.is_a?(::ActiveRecord::Base) && record.class.respond_to?(:rich_text_association_names)
            record.class.rich_text_association_names.each do |association_name|
              field_name = association_name.to_s.sub(/^rich_text_/, "")
              next unless attrs.include?(field_name) && record.respond_to?(field_name)

              base_data[field_name] = record.send(field_name)&.body&.to_s
            end
          end

          base_data
        end
      end
    end
  end
end
