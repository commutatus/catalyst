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

      def action(ct_model, name)
        ct_model.find_action(name) ||
          raise(ArgumentError, unknown(ct_model, "action", name, ct_model.available_actions.map(&:name)))
      end

      def policy_scope(ct_model, name)
        declared = ct_model.policy_scopes.map { |scope| scope[:scope_name].to_s }
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, unknown(ct_model, "policy scope", name, declared)
      end

      def filters(action) = Array(action.filters).compact

      def filter(ct_model, action, name)
        named = filters(action).reject { |filter| filter.filter_type == :search }
        filter = ct_model.find_filter(name, action: action.name) unless name.to_s == "search"
        filter || raise(ArgumentError, unknown(ct_model, "#{action.name} filter", name, named.map(&:db_column_name)))
      end

      def search_filter(ct_model, action)
        ct_model.find_filter(:search, action: action.name) ||
          raise(ArgumentError, "#{ct_model.name} declares no search filter on #{action.name}, so search: would be ignored")
      end

      def sort(ct_model, column)
        find(ct_model.sort_columns, column, &:column) ||
          raise(ArgumentError, unknown(ct_model, "sort column", column, ct_model.sort_columns.map(&:column)))
      end

      def find(collection, name)
        collection.find { |item| yield(item).to_s == name.to_s }
      end

      def unknown(ct_model, kind, name, declared)
        list = declared.map(&:to_s).uniq.sort.map { |item| ":#{item}" }.join(", ")
        "#{ct_model.name} has no catalyst #{kind} :#{name}. Declared: #{list.presence || "none"}"
      end

      def find_model(names)
        names.lazy.filter_map { |name| Catalyst::Model.find_by(name:) }.first
      end
    end
  end
end
