require_relative '../utilities/display_name_helper'

module CmAdmin
  module Mcp
    module ShowSerializer
      include CmAdmin::Utilities::DisplayNameHelper

      module_function

      DEFAULT_PER_TAB = 50

      def serialize(model, ar_object, per_tab: DEFAULT_PER_TAB)
        base_data = ar_object.as_json
        if ar_object.respond_to?(:friendly_id) || ar_object.respond_to?(:formatted_id)
          base_data['friendly_id'] =
            ar_object.try(:friendly_id) || ar_object.try(:formatted_id)
        end

        if ar_object.class.respond_to?(:rich_text_association_names)
          ar_object.class.rich_text_association_names.each do |association_name|
            field_name = association_name.to_s.sub(/^rich_text_/, '')
            if ar_object.respond_to?(field_name)
              rich_text = ar_object.send(field_name)
              base_data[field_name] = process_rich_text_with_mentions(rich_text)
            end
          end
        end

        base_data.merge(
          nested_fields: nested_fields_for(model, ar_object),
          tabs: tabs_for(model, ar_object, per_tab: per_tab)
        )
      end

      def nested_fields_for(model, ar_object)
        result = {}
        Array(model.available_fields[:show]).each do |entity|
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

      def tabs_for(model, ar_object, per_tab:)
        Array(model.available_tabs).filter_map do |tab|
          next unless tab.display_if.call(ar_object)

          serialize_tab(model, tab, ar_object, per_tab)
        end
      end

      def serialize_tab(model, tab, ar_object, per_tab)
        action = tab.action_name.to_s.empty? ? nil : ::CmAdmin::Models::Action.find_by(model, name: tab.action_name.to_s)
        payload = { name: tab.nav_item_name.to_s, action: tab.action_name.to_s, type: action&.layout_type }

        association_name = action&.child_records || tab.action_name.presence
        return payload unless association_name && ar_object.respond_to?(association_name)

        association = ar_object.send(association_name)
        records = if association.is_a?(::ActiveRecord::Relation)
                    associated_records(action, association, per_tab)
                  else
                    Array(association)
                  end

        payload.merge(records: records.map { |r| serialize_record_with_rich_text(r) })
      end

      def associated_records(_action, relation, per_tab)
        klass = relation.klass
        scoped = Authorization.policy_scope(klass).merge(relation)
        scoped.limit(per_tab)
      rescue StandardError
        relation.limit(per_tab)
      end

      def section_visible?(section, ar_object)
        section.display_if.respond_to?(:call) ? section.display_if.call(ar_object) : true
      end

      def serialize_record_with_rich_text(record)
        return record.as_json unless record.is_a?(::ActiveRecord::Base)

        base_data = record.as_json
        if record.class.respond_to?(:rich_text_association_names)
          record.class.rich_text_association_names.each do |association_name|
            field_name = association_name.to_s.sub(/^rich_text_/, '')
            if record.respond_to?(field_name)
              rich_text = record.send(field_name)
              base_data[field_name] = process_rich_text_with_mentions(rich_text)
            end
          end
        end
        base_data
      end

      def record_subset(record, attrs)
        return serialize_record_with_rich_text(record) if attrs.empty?

        base_data = attrs.each_with_object({ 'id' => record.try(:id) }) do |attr, acc|
          next unless record.respond_to?(attr)

          acc[attr] = record.send(attr)
        end

        if record.is_a?(::ActiveRecord::Base) && record.class.respond_to?(:rich_text_association_names)
          record.class.rich_text_association_names.each do |association_name|
            field_name = association_name.to_s.sub(/^rich_text_/, '')
            if record.respond_to?(field_name)
              rich_text = record.send(field_name)
              base_data[field_name] = process_rich_text_with_mentions(rich_text)
            end
          end
        end

        base_data
      end

      def process_rich_text_with_mentions(rich_text)
        return nil unless rich_text

        html = rich_text.body.to_s

        html.gsub(%r{<action-text-attachment[^>]*sgid="([^"]+)"[^>]*></action-text-attachment>}) do
          sgid = ::Regexp.last_match(1)
          begin
            attachable = ActionText::Attachable.from_attachable_sgid(sgid)
            if attachable
              name = display_name(attachable)
              "@#{name}"
            else
              "[Unknown]"
            end
          rescue StandardError => e
            Rails.logger.debug "Error processing mention: #{e.message}"
            "[Unknown]"
          end
        end
      end
    end
  end
end
