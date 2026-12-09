module Catalyst
  module UI
    # The records table used by the index page, the associated index and dashboard
    # table widgets: UI::Table with the table-info section above it, the bulk-select
    # and row-action columns, and the pagination bar below it. Page-specific
    # behaviour (first-column link, per-row actions) is injected as lambdas or the
    # cm model.
    #
    # columns:        Catalyst::Models::Column/Field objects or dashboard-style hashes
    # records:        rows to render
    # viewer:         user the columns' display_if is evaluated for (Current.user)
    # selectable:     render the bulk-action checkbox column
    # bulk_actions:   emits data-bulk-actions="present" (actual bulk actions, not export)
    # hidden_columns: columns kept in the DOM but hidden for the manage-columns feature
    # actions_model:  Catalyst::Model powering the per-row actions dropdown; nil hides it
    # record_link:    lambda (record, raw_column) -> href or nil; wraps the first cell in a link
    # link_text:      lambda (record, raw_column) -> text; defaults to the formatted cell value
    # empty_message:  colspan row rendered when records is empty; nil leaves tbody empty
    # info_count:     table-info-section count text ("23 Users found"); nil skips the section
    # bulk_action_bar: lambda -> html for the hidden bulk-action bar (bulk_action_items)
    # pagination:     Catalyst::UI::Pagination::Component rendered under the table; nil renders none
    module RecordsTable
      class Component < Catalyst::ApplicationComponent
        def initialize(columns:, records:, viewer: nil, selectable: false, bulk_actions: false, hidden_columns: [],
          actions_model: nil, record_link: nil, link_text: nil, empty_message: nil,
          info_count: nil, bulk_action_bar: nil, pagination: nil)
          @columns = columns || []
          @records = records || []
          @viewer = viewer
          @selectable = selectable
          @bulk_actions = bulk_actions
          @hidden_columns = hidden_columns || []
          @actions_model = actions_model
          @record_link = record_link
          @link_text = link_text
          @empty_message = empty_message
          @info_count = info_count
          @bulk_action_bar = bulk_action_bar
          @pagination = pagination
        end

        def info_section?
          @info_count.present? || @bulk_action_bar.present?
        end

        def info_section_class
          class_names("table-info-section", "with-bulk-actions": @bulk_action_bar.present?)
        end

        def selectable?
          @selectable
        end

        def actions?
          @actions_model.present?
        end

        def bulk_actions_attribute
          @bulk_actions ? "present" : "false"
        end

        # The checkbox column is there for export too, so the frozen-column styles
        # key off this rather than the bulk actions.
        def selectable_attribute
          @selectable ? "true" : "false"
        end

        def visible_columns
          @visible_columns ||= @columns.filter_map do |column|
            wrapped = Catalyst::TableColumn.wrap(column, hidden: @hidden_columns.include?(column),
              html_attrs: {"data-column-name" => column_name(column)})
            wrapped if wrapped.visible_to?(@viewer)
          end
        end

        # Only the first column links to the record.
        def record_link_url(record, column, index)
          @record_link&.call(record, column.source) if index.zero?
        end

        # A link_text lambda that returns nothing falls back to the url, not the formatted value.
        def record_link_text(record, column, url)
          @link_text.call(record, column.source).presence || url if @link_text && url.present?
        end

        # Dashboard widgets can render non-AR rows (arrays, hashes), so the id is optional.
        def row_id(record)
          "row-#{record.id}" if record.respond_to?(:id) && record.id
        end

        private

        def column_name(column)
          column.is_a?(Hash) ? (column[:field_name] || column[:field]) : column.field_name
        end
      end
    end
  end
end
