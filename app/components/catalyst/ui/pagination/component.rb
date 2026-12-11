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
    # embedded:         the bar pages a self-contained frame (table_select): the pager and
    #                   per-page links only reload that frame, push no history entry and
    #                   skip the index-preference per-page handling
    module Pagination
      class Component < Catalyst::ApplicationComponent
        include Pagy::Frontend

        DEFAULT_TURBO_FRAME = "index_records".freeze

        def self.default_per_page
          defined?(::DEFAULT_PER_PAGE) ? ::DEFAULT_PER_PAGE : 20
        end

        def initialize(pagy: nil, turbo_frame: nil, per_page: nil, per_page_options: nil, storage_key: nil, embedded: false)
          @pagy = pagy
          @turbo_frame = turbo_frame.presence || DEFAULT_TURBO_FRAME
          @per_page = per_page || default_per_page
          @per_page_options = per_page_options || default_per_page_options
          @storage_key = storage_key
          @embedded = embedded
        end

        def per_page_wrapper_attrs
          @embedded ? {} : {"data-controller" => "index-preference", "data-storage-key" => @storage_key}
        end

        # Embedded bars reload their frame with the new page size; index pages
        # hand the click to index-preference, which also remembers the choice.
        def per_page_link_attrs(option)
          attrs = {:class => class_names("menu-item", active: @per_page == option), "data-per-page" => option}
          return attrs.merge(:href => "#", "data-behaviour" => "ct-per-page") unless @embedded

          query = request.query_parameters.merge("per_page" => option, "page" => 1)
          attrs.merge(:href => "#{request.path}?#{query.to_query}", "data-turbo-frame" => @turbo_frame)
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

        # Dashboard widget and embedded frames reload in place; the index/associated/dashboard
        # page frames push a history entry (matches main's _ct_pagy_nav).
        def turbo_action_attr
          " data-turbo-action='advance'" unless @embedded || @turbo_frame.to_s.start_with?("dashboard_widget_")
        end

        def default_per_page
          self.class.default_per_page
        end

        def default_per_page_options
          defined?(::PER_PAGE_OPTIONS) ? ::PER_PAGE_OPTIONS : [10, 20, 50, 100]
        end
      end
    end
  end
end
