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

        # sort_entity: whatever declares the sorts (a catalyst model or a list view);
        # ct_model is still needed to resolve jsonb and association columns.
        def apply_sorts(ct_model:, records:, sort_params:, ar_object: nil, sort_entity: ct_model)
          requested_or_default_sorts(sort_entity, sort_params, ar_object).each do |sort, params|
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

        # [column, "asc"/"desc"] pairs for sources that sort outside SQL (arrays) or
        # without a catalyst model (relation lambdas).
        def applicable_sort_params(sort_entity, sort_params, ar_object = nil)
          sort_params = sort_params.permit!.to_h if sort_params.respond_to?(:permit!)
          requested_or_default_sorts(sort_entity, sort_params, ar_object).map do |sort, params|
            [sort.column, normalized_direction(params["dir"] || params[:dir])]
          end
        end

        def requested_or_default_sorts(sort_entity, sort_params, ar_object)
          visible_sorts = sort_entity.sort_columns.select { |sort| sort.visible?(ar_object) }
          sorts = applicable_sorts(visible_sorts, sort_params)
          sorts.presence || applicable_sorts(visible_sorts, default_sort_params(sort_entity:))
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
              Arel.sql("CAST(#{ct_model.ar_model.table_name}.#{jsonb_column}->>'#{sort.column}' AS #{datatype}) #{direction} NULLS LAST")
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
                Arel.sql("CAST(#{reflection.table_name}.#{associated_jsonb_column}->>'#{association_column}' AS #{datatype}) #{direction} NULLS LAST")
              )
            end

            if reflection.macro == :has_many
              records = records.select("DISTINCT(#{ct_model.ar_model.table_name}.*), #{reflection.table_name}.#{association_column}")
            end

            return records.order("#{reflection.table_name}.#{association_column} #{direction} NULLS LAST")
          end

          records.order("#{ct_model.ar_model.table_name}.#{sort.column} #{direction} NULLS LAST")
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
