module CmAdmin
  module UI
    # Shared `index-table` markup used by the index page, the associated index and
    # dashboard table widgets, with the table-info section above it and the
    # pagination bar below it. Page-specific behaviour (first-column link, per-row
    # actions) is injected as lambdas or the cm model.
    #
    # columns:        CmAdmin::Models::Column/Field objects or dashboard-style hashes
    # records:        rows to render
    # selectable:     render the bulk-action checkbox column
    # bulk_actions:   emits data-bulk-actions="present" so the sticky-column styles
    #                 shift for the checkbox column (actual bulk actions, not export)
    # hidden_columns: columns kept in the DOM but hidden for the manage-columns feature
    # actions_model:  CmAdmin::Model powering the per-row actions dropdown; nil hides it
    # record_link:    lambda (record, raw_column) -> href or nil; wraps the first cell in a link
    # link_text:      lambda (record, raw_column) -> text; defaults to the formatted cell value
    # empty_message:  colspan row rendered when records is empty; nil leaves tbody empty
    # info_count:     table-info-section count text ("23 Users found"); nil skips the section
    # bulk_action_bar: lambda -> html for the hidden bulk-action bar (bulk_action_items)
    # pagination:     CmAdmin::UI::Pagination::Component rendered under the table; nil renders none
    module Table
      class Component < CmAdmin::ApplicationComponent
        # Normalized view over CmAdmin::Models::Column, CmAdmin::Models::Field and the
        # plain hashes dashboard table widgets can define. `renderable` is the object
        # handed to the field helpers — hashes are wrapped in a real Column since
        # show_field_value expects column readers.
        ColumnView = Struct.new(:raw, :renderable, :field_name, :header, :type, :no_wrap, :cm_css_class, :hidden) do
          def field_type
            (type || :string).to_s
          end
        end

        HASH_COLUMN_ATTRIBUTES = %i[field_type badge_class badge_helper_texts format prefix suffix precision link_text].freeze

        def initialize(columns:, records:, selectable: false, bulk_actions: false, hidden_columns: [],
          actions_model: nil, record_link: nil, link_text: nil, empty_message: nil,
          info_count: nil, bulk_action_bar: nil, pagination: nil)
          @columns = columns || []
          @records = records || []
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

        def visible_columns
          @visible_columns ||= @columns.filter_map do |column|
            next unless column_visible?(column)

            ColumnView.new(
              raw: column,
              renderable: renderable_column(column),
              field_name: column_attr(column, :field_name, :field),
              header: column_attr(column, :header, :label),
              type: column_attr(column, :field_type),
              no_wrap: column_attr(column, :no_wrap),
              cm_css_class: column_attr(column, :cm_css_class),
              hidden: @hidden_columns.include?(column)
            )
          end
        end

        def header_text(column)
          return column.field_name.to_s.humanize if column.header.blank?

          I18n.t(column.header, default: column.header)
        end

        def cell_classes(column)
          class_names(column.cm_css_class, ("text-ellipsis" unless column.no_wrap))
        end

        def cell_value(record, column)
          if helpers.respond_to?(:show_field_value)
            helpers.show_field_value(record, column.renderable)
          elsif column.field_name.present?
            record.send(column.field_name)
          end
        end

        def record_link_url(record, column)
          @record_link&.call(record, column.raw)
        end

        def record_link_text(record, column, url)
          text = @link_text ? @link_text.call(record, column.raw) : cell_value(record, column)
          text.presence || url
        end

        def drawer_partial(column)
          column.raw.try(:drawer_partial) if column.type == :drawer
        end

        def copy_button?(record, column)
          helpers.respond_to?(:display_copy_button?) &&
            column.renderable.respond_to?(:copyable) &&
            helpers.display_copy_button?(column.renderable, record)
        end

        def colspan
          [visible_columns.size + (selectable? ? 1 : 0) + (actions? ? 1 : 0), 1].max
        end

        # Dashboard widgets can render non-AR rows (arrays, hashes), so the id is optional.
        def row_id(record)
          "row-#{record.id}" if record.respond_to?(:id) && record.id
        end

        private

        def column_visible?(column)
          display_if = column_attr(column, :display_if)
          viewable = column.is_a?(Hash) ? column.fetch(:viewable, true) : column.try(:viewable)
          (display_if.nil? || display_if.call(current_user)) && viewable != false
        end

        def current_user
          ::Current.user if defined?(::Current)
        end

        # Dashboard widgets can declare plain hash columns; wrap them so field
        # helpers (show_field_value, copy button) get a real Column.
        def renderable_column(column)
          return column unless column.is_a?(Hash)

          attributes = column.slice(*HASH_COLUMN_ATTRIBUTES)
          CmAdmin::Models::Column.new(column_attr(column, :field_name, :field), attributes)
        end

        def column_attr(column, *names)
          if column.is_a?(Hash)
            names.each { |name| return column[name] if column.key?(name) }
          else
            names.each { |name| return column.public_send(name) if column.respond_to?(name) }
          end
          nil
        end
      end
    end
  end
end
