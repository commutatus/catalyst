require_relative "../dsl_constants"

module Catalyst
  module Models
    class Sort
      attr_accessor :column, :display_name, :default, :default_direction, :datatype, :sort_with, :display_if

      VALID_DIRECTIONS = DslConstants::SORT_DIRECTIONS
      VALID_DATATYPES = DslConstants::SORT_DATATYPES
      DEFAULT_DIRECTION = DslConstants::DEFAULT_SORT_DIRECTION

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

      def normalize_params(params)
        normalized = params.to_h.slice("dir", "type")
        normalized["dir"] = self.class.normalized_direction(normalized["dir"]) if normalized.key?("dir")
        normalized["type"] = self.class.normalized_datatype(datatype || normalized["type"]) if normalized.key?("type")
        normalized
      end

      class << self
        def default_sort_params(sort_entity:)
          default_sorts = sort_entity.sort_columns.select(&:configured_as_default?)
          default_sorts = [sort_entity.sort_columns.first] if default_sorts.blank?
          default_sort_hash = {}

          default_sorts.compact.each do |sort|
            default_sort_hash[sort.column] = {
              dir: sort.default_direction || Catalyst::Models::Sort::DEFAULT_DIRECTION,
              type: sort.datatype
            }
          end
          default_sort_hash
        end

        def apply_sorts(ct_model:, records:, sort_params:, ar_object: nil)
          visible_sorts = ct_model.sort_columns.select { |sort| sort.visible?(ar_object) }
          sorts = applicable_sorts(visible_sorts, sort_params)
          if sorts.any?
            records = records.reorder(nil)
          else
            sorts = applicable_sorts(visible_sorts, default_sort_params(sort_entity: ct_model))
          end

          sorts.each do |sort, params|
            records = sort_records(
              ct_model:,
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

        def sort_records(ct_model:, records:, sort:, direction:, datatype: nil)
          direction = normalized_direction(direction)
          return records.send(sort.sort_with, direction) if sort.sort_with.present?

          datatype = normalized_datatype(sort.datatype || datatype)
          jsonb_column = find_jsonb_column(ct_model, sort.column)
          if jsonb_column.present?
            return records.order(
              jsonb_cast_order(ct_model.ar_model.table_name, jsonb_column, sort.column, datatype, direction)
            )
          end

          reflection = find_sortable_association(ct_model, sort.column)
          if reflection.present?
            association_column = sort.column.sub("#{reflection.name}_", "")
            records = records.joins(reflection.name)
            associated_model = Catalyst::Model.find_by(name: reflection.class_name)
            associated_jsonb_column = find_jsonb_column(associated_model, association_column)
            if associated_jsonb_column.present?
              return records.order(
                jsonb_cast_order(reflection.table_name, associated_jsonb_column, association_column, datatype, direction)
              )
            end

            if reflection.macro == :has_many
              records = records.select("DISTINCT(#{ct_model.ar_model.table_name}.*), #{reflection.table_name}.#{association_column}")
            end

            return records.order("#{reflection.table_name}.#{association_column} #{direction} NULLS LAST")
          end

          records.order("#{ct_model.ar_model.table_name}.#{sort.column} #{direction} NULLS LAST")
        end

        def keyset_order(ct_model:, sort_params:, ar_object: nil)
          visible_sorts = ct_model.sort_columns.select { |sort| sort.visible?(ar_object) }
          sorts = applicable_sorts(visible_sorts, sort_params)
          sorts = applicable_sorts(visible_sorts, default_sort_params(sort_entity: ct_model)) if sorts.empty?
          return if sorts.empty?

          primary_key = ct_model.ar_model.primary_key
          return unless primary_key.is_a?(String)

          order = {}
          sorts.each do |sort, params|
            return nil unless keyset_column?(ct_model, sort)

            order[sort.column.to_sym] ||= normalized_direction(params["dir"] || params[:dir]).to_sym
          end
          order[primary_key.to_sym] ||= order.values.last
          order
        end

        def normalized_direction(direction)
          direction = direction.to_s.downcase
          VALID_DIRECTIONS.include?(direction) ? direction : "asc"
        end

        def normalized_datatype(datatype)
          datatype = datatype.to_s.upcase
          VALID_DATATYPES.include?(datatype) ? datatype : "STRING"
        end

        private

        def keyset_column?(ct_model, sort)
          ar_model = ct_model.ar_model
          column = ar_model.columns_hash[sort.column]
          sort.sort_with.blank? && column.present? && !ar_model.defined_enums.key?(sort.column) && (!column.null || sort.column == ar_model.primary_key) &&
            find_jsonb_column(ct_model, sort.column).blank? && find_sortable_association(ct_model, sort.column).blank?
        end

        def jsonb_cast_order(table, jsonb_column, key, datatype, direction)
          json_value = Arel::Nodes::InfixOperation.new("->>", Arel::Table.new(table)[jsonb_column], Arel::Nodes.build_quoted(key.to_s))
          cast = Arel::Nodes::NamedFunction.new("CAST", [json_value.as(Arel::Nodes::SqlLiteral.new(normalized_datatype(datatype)))])
          ordering = (normalized_direction(direction) == "desc") ? cast.desc : cast.asc
          ordering.nulls_last
        end

        def find_jsonb_column(ct_model, column_name)
          return unless ct_model.ar_model.column_for_attribute(column_name).present?

          ct_model.ar_model.columns.find do |column|
            column.type == :jsonb && ct_model.ar_model.store_accessor(column.name.to_sym)&.include?(column_name.to_sym)
          end&.name
        end

        def find_sortable_association(ct_model, sort_column)
          ct_model.ar_model.reflect_on_all_associations.find do |association|
            association.macro.in?(%i[belongs_to has_one has_many]) && sort_column.start_with?("#{association.name}_")
          end
        end
      end
    end
  end
end
