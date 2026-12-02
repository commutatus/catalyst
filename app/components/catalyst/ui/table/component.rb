module Catalyst
  module UI
    # The bare table every catalyst page shares: wrapper, header row and tbody.
    # It knows nothing about records, forms or pagination; the feature components
    # (RecordsTable, NestedTable, NestedFormTable) render it and pass the rows as the block.
    #
    #   = render Catalyst::UI::Table::Component.new(columns:, variant: :nested) do |table|
    #     - table.with_leading_header do
    #       th Sl No.
    #     - rows.each do |row|
    #       tr ...
    #
    # columns:       Catalyst::TableColumn objects, or anything TableColumn.wrap accepts
    # variant:       :index, :nested (show page) or :form; picks the wrapper and table classes
    # header:        lambda (column) -> html for a header cell; defaults to the column label
    # empty_message: colspan row rendered instead of the block when `empty` is true
    # placeholder:   single header rendered when there are no columns
    # wrapper_html / table_html / body_html: extra attributes, classes are appended
    #
    # leading_header / trailing_header slots add th cells before and after the columns
    # (checkboxes, serial numbers, row actions).
    module Table
      class Component < Catalyst::ApplicationComponent
        VARIANTS = {
          index: {
            wrapper: {:class => "table-wrapper", "data-controller" => "index-table", "data-action" => "scroll->index-table#onScroll"},
            table: {class: "index-table"}
          },
          nested: {wrapper: {class: "nested-table-wrapper"}, table: {class: "nested-table"}},
          form: {wrapper: {class: "nested-form-table-wrapper"}, table: {class: "nested-form-table"}}
        }.freeze

        renders_many :leading_headers
        renders_many :trailing_headers

        attr_reader :columns

        def initialize(columns:, variant: :index, header: nil, empty: false, empty_message: nil, placeholder: nil,
          wrapper_html: {}, table_html: {}, body_html: {})
          @variant = validate_inclusion!(:variant, variant, VARIANTS.keys)
          @columns = Array(columns).map { |column| Catalyst::TableColumn.wrap(column) }
          @header = header
          @empty = empty
          @empty_message = empty_message
          @placeholder = placeholder
          @wrapper_html = wrapper_html
          @table_html = table_html
          @body_html = body_html
        end

        def wrapper_attrs
          merge_attrs(VARIANTS[@variant][:wrapper], @wrapper_html)
        end

        def table_attrs
          merge_attrs(VARIANTS[@variant][:table], @table_html)
        end

        def body_attrs
          merge_attrs({}, @body_html)
        end

        def header_content(column)
          @header ? @header.call(column) : column.header_text
        end

        def placeholder?
          columns.empty? && @placeholder.present?
        end

        def empty_row?
          @empty && @empty_message.present?
        end

        def colspan
          [columns.size + leading_headers.size + trailing_headers.size, 1].max
        end

        private

        def merge_attrs(base, extra)
          extra = (extra || {}).to_h
          classes = class_names(base[:class], extra[:class] || extra["class"])
          base.merge(extra.except(:class, "class")).merge(class: classes.presence)
        end
      end
    end
  end
end
