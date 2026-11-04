module CmAdmin
  module Actions
    module PageViews
      class Create < Actions::Base
        def call
          redirect(CtPageView.create!(ct_page_view_params).apply_url(request.referrer))
        end
      end
    end
  end
end
