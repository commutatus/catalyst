module Catalyst
  module UI
    module TableSelect
      # The table_select form input (`form_field ..., input_type: :table_select`):
      # click a row to select it, and the checked rows submit with the form. With a
      # fetch_config the same table loads into a Turbo Frame with search and paging.
      #
      # @display page form
      class ComponentPreview < ViewComponent::Preview
        Row = Struct.new(:id, :title, :status, :email)

        # @param disabled toggle
        def default(disabled: false)
          render Component.new(input_name: "order[item_ids]", columns:, records:, selected: 2, disabled:)
        end

        # The remote variant (`fetch_config`): rows load into a Turbo Frame from
        # the signed fetch_options URL with search and the index pagination bar,
        # like the demo form's category picker.
        #
        # @param disabled toggle
        def remote(disabled: false)
          render Component.new(input_name: "demo_form[category_ids]", selected: [1], disabled:,
            fetch_url: fetch_url(disabled:))
        end

        private

        def fetch_url(disabled: false)
          columns = [
            Catalyst::Models::Column.new("name", field_type: :string, header: "Name"),
            Catalyst::Models::Column.new("short_code", field_type: :string, header: "Short Code")
          ]
          config = Catalyst::Models::FetchConfig.new(model: "Constant", scope_name: :category)
            .for_table(columns: columns.map { |column| Catalyst::TableColumn.wrap(column).to_h },
              input_name: "demo_form[category_ids]", value_method: :id, disabled:, input_html: {})
          Catalyst::Engine.routes.url_helpers.fetch_options_path(config: config.signed_payload)
        end

        def columns
          [
            Catalyst::Models::Column.new("title", field_type: :string, header: "Title"),
            Catalyst::Models::Column.new("status", field_type: :badge, header: "Status",
              badge_class: {draft: "ct-badge-yellow", live: "ct-badge-green", archived: "ct-badge-gray"}),
            Catalyst::Models::Column.new("email", field_type: :link_to_email, header: "Email")
          ]
        end

        def records
          [
            Row.new(1, "Quarterly report", "draft", "reports@example.com"),
            Row.new(2, "Team announcement", "live", "team@example.com"),
            Row.new(3, "Archived memo", "archived", "memo@example.com")
          ]
        end
      end
    end
  end
end
