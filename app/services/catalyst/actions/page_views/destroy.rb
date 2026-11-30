module Catalyst
  module Actions
    module PageViews
      class Destroy < Actions::Base
        def call
          set_current_ct_page_view
          ct_page_view = owned_page_view
          ct_page_view.destroy
          return redirect(ct_page_view.cleared_url(request.referrer)) if params[:current_ct_page_view_id].to_s == ct_page_view.id.to_s

          render_page_view_list_for(ct_page_view)
        end
      end
    end
  end
end
