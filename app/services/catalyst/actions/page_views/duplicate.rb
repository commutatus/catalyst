module Catalyst
  module Actions
    module PageViews
      class Duplicate < Actions::Base
        def call
          set_current_ct_page_view
          ct_page_view = owned_page_view
          ct_page_view.dup.tap do |copy|
            copy.name = "Copy of #{ct_page_view.name}"
            copy.is_default = false
          end.save!
          render_page_view_list_for(ct_page_view)
        end
      end
    end
  end
end
