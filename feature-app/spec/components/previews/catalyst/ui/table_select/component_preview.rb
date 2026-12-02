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

        private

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
