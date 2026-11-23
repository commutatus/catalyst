module CmAdmin
  module Models
    class Sort
      attr_accessor :column, :display_name, :default, :default_direction, :datatype, :sort_with, :display_if

      VALID_DIRECTIONS = %w[asc desc].freeze
      VALID_DATATYPES = %w[STRING INTEGER NUMERIC DATE TIMESTAMP].freeze
      DEFAULT_DIRECTION = "desc".freeze
      CAST_DATATYPES = {
        "STRING" => "TEXT",
        "INTEGER" => "INTEGER",
        "NUMERIC" => "NUMERIC",
        "DATE" => "DATE",
        "TIMESTAMP" => "TIMESTAMP"
      }.freeze

      def initialize(column:, display_name: nil, default: false, default_direction: nil,
        datatype: nil, sort_with: nil, display_if: nil)
        @column = column.to_s
        @display_name = display_name || @column.titleize
        @default = default
        @default_direction = default_direction
        @datatype = datatype
        @sort_with = sort_with
        @display_if = display_if || ->(_arg) { true }
      end

      def configured_as_default?
        default || default_direction.present?
      end

      def visible?(context)
        display_if.call(context)
      end

      class << self
        def default_sort_params(sort_entity:)
          default_sorts = sort_entity.sort_columns.select(&:configured_as_default?)
          default_sorts = [sort_entity.sort_columns.first] if default_sorts.blank?
          default_sort_hash = {}

          default_sorts.compact.each do |sort|
            default_sort_hash[sort.column] = {
              dir: sort.default_direction || CmAdmin::Models::Sort::DEFAULT_DIRECTION,
              type: sort.datatype
            }
          end
          default_sort_hash
        end

        def apply_sorts(cm_model:, records:, sort_params:, ar_object: nil)
          visible_sorts = cm_model.sort_columns.select { |sort| sort.visible?(ar_object) }
          sorts = applicable_sorts(visible_sorts, sort_params)
          sorts = applicable_sorts(visible_sorts, default_sort_params(sort_entity: cm_model)) if sorts.empty?

          sorts.each do |sort, params|
            records = sort_records(
              cm_model:,
              records:,
              sort:,
              direction: params["dir"] || params[:dir],
              datatype: params["type"] || params[:type]
            )
          end

          records
        end

        def applicable_sorts(visible_sorts, sort_params)
          return [] if sort_params.blank?

          sorts = []
          sort_params.each do |column, params|
            next unless params.respond_to?(:key?)

            sort = visible_sorts.find { |candidate| candidate.column.to_s == column.to_s }
            sorts << [sort, params] if sort
          end
          sorts
        end

        def sort_records(cm_model:, records:, sort:, direction:, datatype: nil)
          direction = normalized_direction(direction)
          return records.send(sort.sort_with, direction) if sort.sort_with.present?

          datatype = normalized_datatype(sort.datatype || datatype)
          jsonb_column = find_jsonb_column(cm_model, sort.column)
          if jsonb_column.present?
            value_node = jsonb_cast_node(cm_model.ar_model.arel_table[jsonb_column], sort.column, datatype)
            return records.order(nulls_last(value_node, direction))
          end

          reflection = find_sortable_association(cm_model, sort.column)
          if reflection.present?
            association_column = sort.column.sub("#{reflection.name}_", "")
            records = records.left_joins(reflection.name)
            associated_table = reflection.klass.arel_table
            associated_model = CmAdmin::Model.find_by(name: reflection.class_name)
            associated_jsonb_column = find_jsonb_column(associated_model, association_column) if associated_model.present?
            value_node = if associated_jsonb_column.present?
              jsonb_cast_node(associated_table[associated_jsonb_column], association_column, datatype)
            else
              associated_table[association_column]
            end

            # One row per parent: order by the most relevant child value (MIN for
            # asc, MAX for desc) instead of DISTINCT(table.*), which duplicated
            # parents and broke counts. left_joins keeps rows without a
            # matching child (NULLS LAST) for every macro.
            if reflection.macro == :has_many
              aggregate = (direction == "desc") ? Arel::Nodes::Max : Arel::Nodes::Min
              return records
                  .group(cm_model.ar_model.arel_table[cm_model.ar_model.primary_key])
                  .order(nulls_last(aggregate.new([value_node]), direction))
            end

            return records.order(nulls_last(value_node, direction))
          end

          records.order(nulls_last(cm_model.ar_model.arel_table[sort.column], direction))
        end

        private

        def normalized_direction(direction)
          direction = direction.to_s.downcase
          VALID_DIRECTIONS.include?(direction) ? direction : "asc"
        end

        def normalized_datatype(datatype)
          datatype = datatype.to_s.upcase
          VALID_DATATYPES.include?(datatype) ? datatype : "STRING"
        end

        def nulls_last(node, direction)
          ordering = (direction == "desc") ? Arel::Nodes::Descending.new(node) : Arel::Nodes::Ascending.new(node)
          Arel::Nodes::NullsLast.new(ordering)
        end

        def jsonb_cast_node(jsonb_attribute, key, datatype)
          # Grouping parenthesizes the extraction: without it `::` binds tighter
          # than `->>`, so Postgres would cast the key literal, not the value.
          extracted = Arel::Nodes::Grouping.new(
            Arel::Nodes::InfixOperation.new(:"->>", jsonb_attribute, Arel::Nodes.build_quoted(key))
          )
          Arel::Nodes::InfixOperation.new(:"::", extracted, Arel::Nodes::SqlLiteral.new(CAST_DATATYPES.fetch(datatype)))
        end

        def find_jsonb_column(cm_model, column_name)
          return unless cm_model.ar_model.column_for_attribute(column_name).present?

          cm_model.ar_model.columns.find do |column|
            column.type == :jsonb &&
              cm_model.ar_model.store_accessor(column.name.to_sym)&.any? { |key| key.to_s == column_name.to_s }
          end&.name
        end

        def find_sortable_association(cm_model, sort_column)
          cm_model.ar_model.reflect_on_all_associations.find do |association|
            association.macro.in?(%i[belongs_to has_one has_many]) && sort_column.start_with?("#{association.name}_")
          end
        end
      end
    end
  end
end
