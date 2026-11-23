module Catalyst
  module Actions
    module PageViews
      class List < Actions::Base
        def call
          set_current_ct_page_view
          render_page_view_list(page_views_for(model.name, params[:associated_ar_model_name]).search_filter(params[:search]))
        end
      end
    end
  end
end
