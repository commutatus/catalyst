module Catalyst
  module UI
    # Pagination bar under index-style tables: per-page dropdown, "Showing x to y"
    # count and the pager links. Rendered by Table::Component when it is given one,
    # and by the catalyst/main/pagination_bar partial for card views.
    #
    # pagy:             Pagy object; nil renders only the per-page dropdown. A planner
    #                   estimate (pagy.vars[:estimated_count]) shows the total as "N+"
    # turbo_frame:      frame the pager links target (index_records, associated_records, dashboard_records)
    # per_page:         currently selected page size
    # per_page_options: page sizes offered in the dropdown
    # storage_key:      index-preference storage key (model:action) the dropdown saves to
    module Pagination
      class Component < Catalyst::ApplicationComponent
        include Pagy::Frontend

        DEFAULT_TURBO_FRAME = "index_records".freeze

        def initialize(pagy: nil, turbo_frame: nil, per_page: nil, per_page_options: nil, storage_key: nil)
          @pagy = pagy
          @turbo_frame = turbo_frame.presence || DEFAULT_TURBO_FRAME
          @per_page = per_page || default_per_page
          @per_page_options = per_page_options || default_per_page_options
          @storage_key = storage_key
        end

        def count_text
          "Showing #{number_with_delimiter(@pagy.from.to_i)} to #{number_with_delimiter(@pagy.to.to_i)} " \
            "out of #{number_with_delimiter(@pagy.count.to_i)}#{"+" if estimated_count?}"
        end

        def estimated_count?
          @pagy.vars[:estimated_count].present?
        end

        def page_link
          @page_link ||= pagy_link_proc(@pagy, link_extra: "data-turbo-frame='#{@turbo_frame}'#{turbo_action_attr}")
        end

        def chevron(direction)
          tag.i(class: "fas fa-chevron-#{direction}")
        end

        private

        # Dashboard widget frames reload in place; the index/associated/dashboard
        # page frames push a history entry (matches main's _ct_pagy_nav).
        def turbo_action_attr
          " data-turbo-action='advance'" unless @turbo_frame.to_s.start_with?("dashboard_widget_")
        end

        def default_per_page
          defined?(::DEFAULT_PER_PAGE) ? ::DEFAULT_PER_PAGE : 20
        end

        def default_per_page_options
          defined?(::PER_PAGE_OPTIONS) ? ::PER_PAGE_OPTIONS : [10, 20, 50, 100]
        end
      end
    end
  end
end
