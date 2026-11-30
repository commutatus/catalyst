module Catalyst
  module Actions
    module PageViews
      class Update < Actions::Base
        def call
          set_current_ct_page_view
          ct_page_view = owned_page_view
          attributes = if params[:ct_page_view]&.key?(:filter_params)
            ct_page_view_params.compact
          else
            params.require(:ct_page_view).permit(:name, :is_default)
          end
          ct_page_view.update!(attributes)
          render_page_view_list_for(ct_page_view)
        end
      end
    end
  end
end
