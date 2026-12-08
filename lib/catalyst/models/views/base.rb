require_relative "context"
require_relative "result"
require_relative "sources/relation"
require_relative "sources/array"

module Catalyst
  module Models
    module Views
      # Everything a list needs: where its rows come from (the source), its columns,
      # filters, sorts, scopes and eager loads, and how it is paged. #load turns a
      # request into a Result, whatever the source.
      #
      # Index pages and has_many tabs get one implicitly through their action
      # (Action#view, wired to the model by Model#view_for), so the existing
      # `column`, `filter`, `scope_list` and `eager_load_associations` DSL declares
      # onto it. Dashboard tables are views of their own (Models::Table).
      #
      # A source is a lambda returning a relation or an array; with none, an index
      # lists the model's policy scope and a tab lists the parent record's association.
      class Base
        attr_accessor :source, :columns, :filters, :scopes, :per_page, :action, :owner
        attr_reader :eager_load_associations
        attr_writer :name, :sort_columns

        def name
          @name || action&.name
        end

        def initialize(name: nil, source: nil, per_page: nil, action: nil, &)
          @name = name
          @source = source
          @per_page = per_page
          @action = action
          @columns = []
          @filters = []
          @scopes = []
          @sort_columns = []
          @eager_load_associations = []
          instance_eval(&) if block_given?
        end

        def eager_load_associations=(associations)
          @eager_load_associations = Array(associations)
        end

        def column(field_name, options = {})
          @columns << Catalyst::Models::Column.new(field_name, options)
        end

        def filter(db_column_name, filter_type, options = {})
          @filters << Catalyst::Models::Filter.new(db_column_name:, filter_type:, options:)
        end

        def sort(column:, display_name: nil, default: false, default_direction: nil, datatype: nil, sort_with: nil,
          display_if: nil)
          @sort_columns.reject! { |sort| sort.column == column.to_s }
          @sort_columns << Catalyst::Models::Sort.new(column:, display_name:, default:, default_direction:, datatype:,
            sort_with:, display_if:)
        end

        def scope_list(scopes)
          @scopes = scopes
        end

        def paginate(per_page)
          @per_page = per_page
        end

        def tab?
          action&.tab_action? || false
        end

        # The model whose rows are listed: the associated model for a has_many tab.
        def listed_model
          return owner unless tab?

          return associated_model || owner unless owner

          @listed_model ||= associated_model
          @listed_model || owner
        end

        # A tab borrows what it doesn't declare (filters, sorts, eager loads) from its
        # associated model's index view.
        def fallback_view
          return unless tab?

          index_action = listed_model && Catalyst::Models::Action.find_by(listed_model, name: "index")
          listed_model.view_for(index_action) if index_action
        end

        def sort_columns
          @sort_columns.presence || (tab? ? fallback_view&.sort_columns : owner&.sort_columns) || []
        end

        # The view whose filters apply: a tab uses its associated index's filters when
        # that index declares any, otherwise its own.
        def filter_view
          fallback = fallback_view
          fallback&.filters.present? ? fallback : self
        end

        def effective_filters
          filter_view.filters || []
        end

        def effective_eager_load_associations
          eager_load_associations.presence || fallback_view&.eager_load_associations || []
        end

        # Applies the scopes and eager loads to a relation; arrays are returned as they are.
        # Also used by the kanban board, which pages per lane outside #load.
        def prepare(records)
          return records unless records.is_a?(ActiveRecord::Relation)

          scope_names = (Array(owner&.default_scopes) + Array(scopes)).compact.uniq
          records = scope_names.reduce(records) { |relation, scope| relation.public_send(scope) }
          preloads = effective_eager_load_associations
          records = records.lazy_preload(*preloads) if preloads.present? && records.group_values.blank?
          records
        end

        # Whether #load sorts the rows. A dashboard table whose host method builds the
        # rows sorts them there.
        def sorts_rows?
          true
        end

        def page_size(context)
          context.per_page.presence || per_page.presence || self.class.default_per_page
        end

        def self.default_per_page
          defined?(::DEFAULT_PER_PAGE) ? ::DEFAULT_PER_PAGE : Pagy::VARS[:items]
        end

        # records: rows the caller already scoped (the policy scope); nil reads the source.
        def load(params:, context: Context.new, filter_params: {}, records: nil)
          rows = records.nil? ? rows_from_source(context) : records
          loader = if rows.is_a?(ActiveRecord::Relation)
            Sources::Relation.new(self, rows, sort_model: listed_model)
          else
            Sources::Array.new(self, rows.to_a)
          end
          pagy, page = loader.load(params:, filter_params: filter_params || {}, context:)
          Result.new(rows: page, pagy:, parent_record: context.parent_record,
            associated_model: (listed_model&.name if tab?))
        end

        private

        # Found through the association, so namespaced (Catalyst::ApiToken) and STI
        # children resolve; associated_model_name is only the fallback.
        def associated_model
          reflection = action.child_records && owner&.ar_model&.reflect_on_association(action.child_records)
          name = if reflection.nil? then action.associated_model_name
          elsif reflection.klass.column_names.include?("type") then reflection.plural_name.classify
          else reflection.klass.name
          end
          Catalyst::Model.find_by(name:) || Catalyst::Model.find_by(name: action.associated_model_name)
        end

        def rows_from_source(context)
          return source.arity.zero? ? source.call : source.call(context) if source

          raise ArgumentError, "#{name} has no source: pass `source:` or load it through its action" unless owner

          if tab?
            children = context.parent_record.public_send(action.child_records)
            Catalyst::Authorization.policy_scope(owner.name, action.name, children)
          else
            Catalyst::Authorization.policy_scope(owner.name, :index)
          end
        end
      end
    end
  end
end
