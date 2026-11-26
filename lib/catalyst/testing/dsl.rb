module Catalyst
  module Testing
    # Looks names up in a model's catalyst block. An unknown name raises with the declared ones,
    # so a typo fails the spec instead of testing nothing.
    module Dsl
      module_function

      def model(target)
        return target if target.is_a?(Catalyst::Model)

        klass = target.is_a?(ActiveRecord::Base) ? target.class : target
        names = klass.is_a?(Class) ? klass.ancestors.grep(Class).map(&:name) : [klass.to_s]
        find_model(names) || (Catalyst::Testing.models && find_model(names)) ||
          raise(ArgumentError, "#{names.first} has no catalyst block")
      end

      def action(cm_model, name)
        cm_model.find_action(name) ||
          raise(ArgumentError, unknown(cm_model, "action", name, cm_model.available_actions.map(&:name)))
      end

      def policy_scope(cm_model, name)
        declared = cm_model.policy_scopes.map { |scope| scope[:scope_name].to_s }
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, unknown(cm_model, "policy scope", name, declared)
      end

      def filters(action) = Array(action.filters).compact

      def filter(cm_model, action, name)
        named = filters(action).reject { |filter| filter.filter_type == :search }
        filter = cm_model.find_filter(name, action: action.name) unless name.to_s == "search"
        filter || raise(ArgumentError, unknown(cm_model, "#{action.name} filter", name, named.map(&:db_column_name)))
      end

      def search_filter(cm_model, action)
        cm_model.find_filter(:search, action: action.name) ||
          raise(ArgumentError, "#{cm_model.name} declares no search filter on #{action.name}, so search: would be ignored")
      end

      def sort(cm_model, column)
        find(cm_model.sort_columns, column, &:column) ||
          raise(ArgumentError, unknown(cm_model, "sort column", column, cm_model.sort_columns.map(&:column)))
      end

      def find(collection, name)
        collection.find { |item| yield(item).to_s == name.to_s }
      end

      def unknown(cm_model, kind, name, declared)
        list = declared.map(&:to_s).uniq.sort.map { |item| ":#{item}" }.join(", ")
        "#{cm_model.name} has no catalyst #{kind} :#{name}. Declared: #{list.presence || "none"}"
      end

      def find_model(names)
        names.lazy.filter_map { |name| Catalyst::Model.find_by(name:) }.first
      end
    end
  end
end
