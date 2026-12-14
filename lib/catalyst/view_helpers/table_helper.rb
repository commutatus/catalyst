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
      # show page, carrying the cm breadcrumb chain (and card/kanban view type) forward.
      def associated_record_link(model, associated_model, action)
        lambda do |record, _column|
          next unless is_show_action_available(associated_model, record)

          new_entry = {"model" => model.name.underscore, "id" => params[:id], "associated" => action.name.to_s}
          bc_query = ct_bc_query_string(build_ct_bc_chain(new_entry, params[:ct_bc]))
          path = "#{Catalyst::Engine.mount_path}/#{associated_model.name.tableize}/#{record.id}?#{bc_query}"
          path += "&view_type=#{params[:view_type]}" if params[:view_type].present?
          path
        end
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
    end
  end
end
