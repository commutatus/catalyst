module CmAdmin
  module Mcp
    # Builds the JSON payload returned by <model>_show MCP tools, enriched
    # with two pieces of context that mirror the cm-admin show page:
    #   * nested_fields  — associations declared via `nested_form_field`
    #     inside any cm_section under `cm_show`. Each is returned as an
    #     array of records limited to the fields declared in the DSL.
    #   * tabs           — non-default tabs declared via `tab name, action_name`.
    #     Tabs that target an association (`associated_model`/`child_records`)
    #     return the associated records (policy-scoped). Static tabs return
    #     just their metadata.
    module ShowSerializer
      module_function

      DEFAULT_PER_TAB = 50

      def serialize(model, ar_object, per_tab: DEFAULT_PER_TAB)
        ar_object.as_json.merge(
          nested_fields: nested_fields_for(model, ar_object),
          tabs: tabs_for(model, ar_object, per_tab: per_tab)
        )
      end

      # ---- nested fields --------------------------------------------------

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

      # ---- tabs -----------------------------------------------------------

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

        payload.merge(records: records.map(&:as_json))
      end

      def associated_records(_action, relation, per_tab)
        klass = relation.klass
        scoped = Authorization.policy_scope(klass).merge(relation)
        scoped.limit(per_tab)
      rescue StandardError
        relation.limit(per_tab)
      end

      # ---- helpers --------------------------------------------------------

      def section_visible?(section, ar_object)
        section.display_if.respond_to?(:call) ? section.display_if.call(ar_object) : true
      end

      def record_subset(record, attrs)
        return record.as_json if attrs.empty?

        attrs.each_with_object({ 'id' => record.try(:id) }) do |attr, acc|
          next unless record.respond_to?(attr)

          acc[attr] = record.send(attr)
        end
      end
    end
  end
end
