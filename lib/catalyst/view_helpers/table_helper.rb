module Catalyst
  module ViewHelpers
    module TableHelper
      # The record_link lambdas receive the raw source column (column.source), whose
      # field_type is a symbol; only TableColumn stringifies it.
      NON_LINKABLE_FIELD_TYPES = %i[link custom attachment drawer image].freeze

      # The first column of the index table links to the record's show page, except
      # for field types that render their own interactive content.
      def index_record_link(ct_model)
        lambda do |record, column|
          next unless is_show_action_available(ct_model, record)
          next if NON_LINKABLE_FIELD_TYPES.include?(column.field_type)

          ct_path(:show, record, record)
        end
      end

      def index_record_link_text
        ->(record, column) { safe_first_column_field_text(record, column) }
      end

      # The first column of an associated index table links to the associated record's
      # show page, carrying the ct breadcrumb chain (and card/kanban view type) forward.
      def associated_record_link(model, associated_model, action)
        lambda do |record, _column|
          next unless is_show_action_available(associated_model, record)

          new_entry = {"model" => model.name.underscore, "id" => params[:id], "associated" => action.name.to_s}
          bc_query = ct_bc_query_string(build_ct_bc_chain(new_entry, params[:ct_bc]))
          path = "#{Catalyst::Engine.mount_path}/#{associated_model.route_key}/#{record.id}?#{bc_query}"
          path += "&view_type=#{params[:view_type]}" if params[:view_type].present?
          path
        end
      end

      # The Views::Context for the index page's table.
      def index_view_context
        bulk_actions = actions_filter(@model, @model.ar_model, :bulk_action)
        list_view_context(
          bulk_actions:,
          export: Catalyst::Authorization.allowed?(@model.name, @model.ar_model, :export),
          actions_model: @model,
          record_link: index_record_link(@model),
          link_text: index_record_link_text,
          records_name: @model.formatted_name
        )
      end

      # The Views::Context for a has_many tab's table.
      def associated_view_context
        bulk_actions = actions_filter(@associated_model, @ar_object, :bulk_action, missing: :allow)
        list_view_context(
          bulk_actions:,
          export: Catalyst::Authorization.allowed?(@model.name, @ar_object, "export_#{@action.name}"),
          actions_model: (@associated_model if row_action_available?(@associated_model, @associated_ar_object)),
          record_link: associated_record_link(@model, @associated_model, @action),
          records_name: @action.child_records.to_s,
          parent_record: @ar_object,
          turbo_frame: "associated_records"
        )
      end

      # The Views::Context for a dashboard table widget: no row links or actions, and a
      # pager only when there is more than one page.
      def dashboard_table_view_context
        Catalyst::Models::Views::Context.new(
          viewer: ::Current.user,
          turbo_frame: params[:widget_id].present? ? "dashboard_widget_#{params[:widget_id]}" : "dashboard_records",
          paginate: :when_multiple_pages,
          empty_message: "No records found"
        )
      end

      # Host apps rendering the dashboard_table partial with the old records/pagy
      # locals get a Result built from them; a nil pagy means one page of everything.
      def dashboard_table_result(records, pagy)
        pagy ||= Pagy.new(count: records.size, items: [records.size, 1].max)
        Catalyst::Models::Views::Result.new(rows: records, pagy:)
      end

      # Read-only table of associated records in a show-page section.
      def nested_records_table(nested_field, ar_object)
        Catalyst::UI::NestedTable::Component.new(
          fields: nested_field.fields,
          records: ar_object.send(nested_field.field_name),
          name: nested_field.field_name,
          label: nested_field.label,
          serial_numbers: nested_field.show_serial_numbers.call(ar_object)
        )
      end

      # Pagination bar for index-style tables, carrying the per-page size and the
      # index-preference storage key from the current page view.
      def table_pagination(pagy, turbo_frame: nil)
        Catalyst::UI::Pagination::Component.new(pagy:, turbo_frame:, per_page: @records_per_page, storage_key: index_view_state_key)
      end

      # "23 users found" above index-style tables and cards; "60,000+ ..." when the
      # total is the planner estimate (see Catalyst::RecordRelation#fast_count).
      def table_records_count(pagy, records_name)
        humanized_ar_collection_count(pagy.count, records_name, estimated: pagy.vars[:estimated_count])
      end

      private

      # Index and tab tables share the page view's columns and per-page size, and show
      # the checkbox column for bulk actions or export.
      def list_view_context(bulk_actions:, export:, **)
        Catalyst::Models::Views::Context.new(
          viewer: ::Current.user,
          per_page: @records_per_page,
          selected_columns: @selected_columns,
          hidden_columns: @hidden_columns,
          selectable: bulk_actions.present? || export,
          bulk_actions:,
          bulk_action_bar: (-> { bulk_action_items(bulk_actions, "index") } if bulk_actions.present?),
          storage_key: index_view_state_key,
          **
        )
      end
    end
  end
end
