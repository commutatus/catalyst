module Catalyst
  module UI
    module Pagination
      # @display page index
      class ComponentPreview < ViewComponent::Preview
        # @param count number
        # @param page number
        # @param per_page select { choices: [10, 20, 50, 100] }
        # @param estimated toggle "Total is a planner estimate (fast_count)"
        def playground(count: 235, page: 3, per_page: 20, estimated: false)
          per_page = per_page.to_i
          pagy = Pagy.new(count: count.to_i, page: page.to_i, items: per_page, estimated_count: estimated)
          render Component.new(pagy:, per_page:)
        end

        def single_page
          render Component.new(pagy: Pagy.new(count: 3, page: 1, items: 20))
        end

        # Embedded in a self-contained Turbo Frame (e.g. the remote table_select):
        # pager and per-page links reload only that frame — no index-preference
        # storage and no history entry.
        def embedded
          pagy = Pagy.new(count: 235, page: 3, items: 20)
          render Component.new(pagy:, turbo_frame: "order_item_ids_table_select", embedded: true)
        end

        # Without a pagy object only the per-page dropdown renders.
        def without_pagy
          render Component.new
        end
      end
    end
  end
end
