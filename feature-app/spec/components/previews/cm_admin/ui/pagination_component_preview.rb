module CmAdmin
  module UI
    # @display page index
    class PaginationComponentPreview < ViewComponent::Preview
      # @param count number
      # @param page number
      # @param per_page select { choices: [10, 20, 50, 100] }
      # @param estimated toggle "Total is a planner estimate (fast_count)"
      def playground(count: 235, page: 3, per_page: 20, estimated: false)
        per_page = per_page.to_i
        pagy = Pagy.new(count: count.to_i, page: page.to_i, items: per_page, estimated_count: estimated)
        render PaginationComponent.new(pagy:, per_page:)
      end

      def single_page
        render PaginationComponent.new(pagy: Pagy.new(count: 3, page: 1, items: 20))
      end

      # Without a pagy object only the per-page dropdown renders.
      def without_pagy
        render PaginationComponent.new
      end
    end
  end
end
