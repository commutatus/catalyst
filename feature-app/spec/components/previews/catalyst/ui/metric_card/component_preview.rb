module Catalyst
  module UI
    module MetricCard
      class ComponentPreview < ViewComponent::Preview
        GRID = "catalyst/ui/metric_card/component_preview/grid".freeze

        # Every option of a metric card. Leave `previous` and `change` empty for a bare number; `change` states the
        # percentage itself and wins over the one worked out from `previous`.
        #
        # @param title text
        # @param value text "A number, or text such as 4h 12m"
        # @param previous number
        # @param change number "Percentage, e.g. 4.2 or -3"
        # @param period text
        # @param description text
        # @param align select { choices: [left, center, right] }
        # @param in_card toggle "Inside a dashboard card"
        def playground(title: "Page views", value: "16431", previous: 14_226, change: nil, period: "last period",
          description: "", align: "left", in_card: true)
          card = {title: title.presence, value: cast(value), previous: previous.presence, change: change.presence,
                  period: period.presence || "last period", description: description.presence, align: align.to_s}
          return render(Component.new(**card)) unless in_card

          render_with_template(template: GRID, locals: {cards: [card], per_row: 4})
        end

        # Four headline numbers in a row, as on a dashboard.
        def kpi_row
          render_with_template(template: GRID, locals: {per_row: 4, cards: [
            {title: "Page views", value: 16_431, previous: 14_226},
            {title: "Visitors", value: 6_225, previous: 6_020},
            {title: "Clicks", value: 2_832, previous: 3_164},
            {title: "Orders", value: 1_224, previous: 1_172}
          ]})
        end

        # The same card aligned left (the default), centre and right.
        def alignments
          card = {title: "Page views", value: 16_431, previous: 14_226, description: "All channels"}
          render_with_template(template: GRID, locals: {per_row: 3, cards: %i[left center right].map { |align| card.merge(title: "Align #{align}", align:) }})
        end

        # Rise, fall, no change, nothing to compare with and a stated change.
        def trends
          render_with_template(template: GRID, locals: {per_row: 4, cards: [
            {title: "Rise", value: 120, previous: 100},
            {title: "Fall", value: 80, previous: 100},
            {title: "No change", value: 100, previous: 100},
            {title: "Previous was zero", value: 5, previous: 0},
            {title: "Stated change", value: 68, change: 4.2, description: "Share of requests on track"},
            {title: "Stated fall", value: 68, change: -1.5, period: "last quarter"},
            {title: "Large numbers", value: 1_234_567_890, previous: 987_654_321, period: "last year"},
            {title: "Decimals", value: 12.5, previous: 9.75}
          ]})
        end

        # Values that are not plain numbers are printed as they are, so units and durations work.
        def text_values
          render_with_template(template: GRID, locals: {per_row: 4, cards: [
            {title: "Median response", value: "4h 12m", description: "From first reply"},
            {title: "Revenue", value: "$446.7K", change: 24.4, period: "last period"},
            {title: "SLA met", value: "98.2%", previous: 97.1},
            {title: "Status", value: "On track"}
          ]})
        end

        def falling
          render Component.new(title: "Clicks", value: 2_832, previous: 3_164)
        end

        def without_comparison
          render Component.new(title: "Total users", value: 1_224, description: "All registered users")
        end

        private

        def cast(value)
          return value unless value.is_a?(String)

          Integer(value, exception: false) || Float(value, exception: false) || value
        end
      end
    end
  end
end
