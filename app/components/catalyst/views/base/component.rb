module Catalyst
  module Views
    # Renders a list view: the "23 users found" / selected-count / bulk-action bar
    # above the table, UI::Table with the bulk-select and row-action columns, and the
    # pagination bar below it. Used by the index page, has_many tabs and dashboard
    # table widgets.
    #
    # view:    Catalyst::Models::Views::Base; supplies the columns
    # result:  Catalyst::Models::Views::Result from view.load; supplies the rows and pagy
    # context: Catalyst::Models::Views::Context; everything that differs per page
    module Base
      class Component < Catalyst::ApplicationComponent
        def initialize(view:, result:, context: Catalyst::Models::Views::Context.new)
          @view = view
          @result = result
          @context = context
        end

        def records
          @result.rows
        end

        def info_section?
          @context.records_name.present? || bulk_action_bar?
        end

        def info_section_class
          class_names("table-info-section", "with-bulk-actions": bulk_action_bar?)
        end

        def info_count
          @result.count_text(@context.records_name) if @context.records_name.present?
        end

        def bulk_action_bar?
          @context.bulk_action_bar.present?
        end

        def selectable?
          @context.selectable
        end

        def actions?
          @context.actions_model.present?
        end

        def bulk_actions_attribute
          @context.bulk_actions.present? ? "present" : "false"
        end

        # The checkbox column is there for export too, so the frozen-column styles
        # key off this rather than the bulk actions.
        def selectable_attribute
          selectable? ? "true" : "false"
        end

        def visible_columns
          @visible_columns ||= (selected_columns + hidden_columns).filter_map do |column|
            wrapped = Catalyst::TableColumn.wrap(column, hidden: hidden_columns.include?(column),
              html_attrs: {"data-column-name" => column_name(column)})
            wrapped if wrapped.visible_to?(@context.viewer)
          end
        end

        # Only the first column links to the record.
        def record_link_url(record, column, index)
          @context.record_link&.call(record, column.source) if index.zero?
        end

        # A link_text lambda that returns nothing falls back to the url, not the formatted value.
        def record_link_text(record, column, url)
          @context.link_text.call(record, column.source).presence || url if @context.link_text && url.present?
        end

        # Dashboard tables can list non-AR rows (arrays, hashes), so the id is optional.
        def row_id(record)
          "row-#{record.id}" if record.respond_to?(:id) && record.id
        end

        def pagination
          case @context.paginate
          when :never then nil
          when :when_multiple_pages then pagination_component if @result.pagy.pages > 1
          else pagination_component
          end
        end

        private

        # Without a page view, the view's columns show unless they are declared viewable: false.
        def selected_columns
          @context.selected_columns || @view.columns.reject { |column| non_viewable?(column) }
        end

        def hidden_columns
          @hidden_columns ||= @context.selected_columns ? Array(@context.hidden_columns) : @view.columns.select { |column| non_viewable?(column) }
        end

        def non_viewable?(column)
          column.is_a?(Hash) ? column[:viewable] == false : column.respond_to?(:viewable) && !column.viewable
        end

        def column_name(column)
          column.is_a?(Hash) ? (column[:field_name] || column[:field]) : column.field_name
        end

        def pagination_component
          Catalyst::UI::Pagination::Component.new(pagy: @result.pagy, turbo_frame: @context.turbo_frame,
            per_page: @view.page_size(@context), storage_key: @context.storage_key)
        end
      end
    end
  end
end
