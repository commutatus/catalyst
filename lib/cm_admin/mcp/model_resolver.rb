module CmAdmin
  module Mcp
    module ModelResolver
      SELECT_INPUT_TYPES = %i[single_select multi_select].freeze

      module_function

      def mcp_models
        ::CmAdmin.config.cm_admin_models.select(&:mcp_enabled?)
      end

      def find_model!(model_name)
        mcp_models.find { |m| m.name.underscore == model_name.to_s } || raise("Model not found or MCP disabled: #{model_name}")
      end

      def apply_filters(records, ar_model, filters)
        return records if filters.blank?

        cm_model = ::CmAdmin.config.cm_admin_models.find { |m| m.name == ar_model.name }
        index_action = cm_model && ::CmAdmin::Models::Action.find_by(cm_model, name: 'index')
        return records unless index_action&.filters&.any?

        ::CmAdmin::Models::Filter.filtered_data(transform_filters(filters, index_action.filters), records, index_action.filters)
      end

      def transform_filters(filters, filter_definitions)
        filters.each_with_object({}) do |(column_name, value), acc|
          filter_def = filter_definitions.find { |f| Array(f.db_column_name).first.to_s == column_name.to_s }
          next unless filter_def

          filter_type = filter_def.filter_type.to_s
          value = Array(value) if filter_type.to_s == 'multi_select'

          if filter_type == 'search'
            acc[filter_type] = value
          else
            (acc[filter_type] ||= {})[column_name] = value
          end
        end
      end

      def safe_order(records, ar_model, sort_column, sort_direction)
        return records unless ar_model.column_names.include?(sort_column.to_s)
        return records unless %w[asc desc].include?(sort_direction.to_s.downcase)

        records.order(sort_column => sort_direction.to_sym)
      end

      def filter_schema(model)
        index_action = ::CmAdmin::Models::Action.find_by(model, name: 'index')
        return { properties: {}, required: [] } unless index_action

        properties = index_action.filters.each_with_object({}) do |filter, acc|
          next if filter.filter_type == :search

          name = Array(filter.db_column_name).first.to_s
          acc[name] = build_filter_schema(filter, name, model.name)
        end

        { properties: properties, required: [] }.with_indifferent_access
      rescue StandardError => e
        Rails.logger.error "[mcp] filter schema error for #{model.name}: #{e.message}"
        { properties: {}, required: [] }.with_indifferent_access
      end

      def build_filter_schema(filter, filter_name, model_name)
        schema = {
          type: filter.filter_type == :multi_select ? 'array' : 'string',
          description: filter.placeholder || filter.display_name || filter_name.humanize,
          'x-filter-type' => filter.filter_type.to_s
        }.with_indifferent_access
        schema[:items] = { type: 'string' } if filter.filter_type == :multi_select
        return schema unless SELECT_INPUT_TYPES.include?(filter.filter_type)

        if filter.helper_method
          schema['x-helper-method'] = filter.helper_method.to_s
          schema['x-model-name'] = model_name
        elsif filter.collection.present?
          schema['x-collection'] = filter.collection.to_s
        end
        schema
      end

      def lookup_options(helper_method, model_name = nil, context = nil)
        sym = helper_method.to_sym
        record = build_context_record(context)

        if ::CmAdmin::CustomHelper.method_defined?(sym)
          helper = build_helper_context
          return record ? helper.send(sym, record) : helper.send(sym)
        end

        if model_name.present?
          model_class = model_name.constantize
          return record ? model_class.send(sym, record) : model_class.send(sym) if model_class.respond_to?(sym)
        end

        ::CmAdmin.config.cm_admin_models.each do |model|
          klass = model.name.constantize
          next unless klass.respond_to?(sym)

          return record ? klass.send(sym, record) : klass.send(sym)
        end
        []
      rescue StandardError => e
        Rails.logger.error "[mcp] lookup_options error for #{helper_method}: #{e.message}"
        []
      end

      def build_context_record(context)
        return nil if context.blank?

        OpenStruct.new(context.is_a?(Hash) ? context : context.to_h)
      end

      def build_helper_context
        helper = Object.new.extend(::CmAdmin::CustomHelper)
        helper.define_singleton_method(:params) { ActionController::Parameters.new }
        helper
      end
    end
  end
end
