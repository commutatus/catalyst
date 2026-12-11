module Catalyst
  module Models
    module Views
      module Sources
        # Loads a view whose rows are already in memory (an array of records or
        # hashes, or a grouped relation): the rows are sorted by key and paged in
        # Ruby. There is no SQL to filter with, so a view of this kind can't
        # declare filters.
        class Array
          def initialize(view, rows)
            @view = view
            @rows = rows
          end

          def load(params:, filter_params:, context:)
            if @view.effective_filters.present? && filter_params.present?
              raise ArgumentError, "#{@view.name} lists an array, which can't be filtered in SQL: remove its filters"
            end

            sort_param = Catalyst::Models::Sort.applicable_sort_params(@view, params[:sort], context.sort_context).first if @view.sorts_rows?
            rows = sort_param ? sort_rows(@rows, *sort_param) : @rows
            Sources::Array.new(@view, rows).paginate(page: params[:page], per_page: @view.page_size(context))
          end

          # A page past the end goes back to the first page rather than raising, as
          # dashboard tables have always done.
          def paginate(page:, per_page:)
            page = page.to_i
            page = 1 if page < 1 || page > (@rows.size.to_f / per_page).ceil
            pagy = Pagy.new(count: @rows.size, page:, items: per_page)
            [pagy, @rows[pagy.offset, pagy.items] || []]
          end

          private

          # Sorts in-memory rows by one column.
          #
          # rows:      Array of hashes (string or symbol keys) or objects (records, structs)
          # column:    the sort's column name, a String
          # direction: "asc" or "desc"
          #
          # Returns a new Array; @rows must not be mutated. Rows without a value go last
          # in both directions, like the NULLS LAST of the SQL sorts, and rows with equal
          # values keep the order the source gave them.
          def sort_rows(rows, column, direction)
            present, missing = rows.each_with_index.partition { |row, _index| !sort_value(row, column).nil? }
            sign = (direction == "desc") ? -1 : 1
            sorted = present.sort do |(a, a_index), (b, b_index)|
              comparison = sort_value(a, column) <=> sort_value(b, column)
              raise ArgumentError, "#{@view.name} can't sort #{column}: its values don't compare" if comparison.nil?

              comparison.zero? ? a_index <=> b_index : comparison * sign
            end
            (sorted + missing).map(&:first)
          end

          def sort_value(row, column)
            return row.fetch(column) { row[column.to_sym] } if row.is_a?(Hash)

            row.public_send(column) if row.respond_to?(column)
          end
        end
      end
    end
  end
end
