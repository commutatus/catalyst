module Catalyst
  # The page behind the app's "More" tab: the sidebar as a full-screen list.
  class HotwireNativeMenuController < ApplicationController
    helper Catalyst::ViewHelpers
    helper ::LocalTimeHelper
    # The layout links to the host app's routes (sign out, root), as it does on the model pages.
    helper Rails.application.routes.url_helpers

    before_action { Catalyst::Authorization.load_permissions }

    def show
      @page_title = t("catalyst.hotwire_native.more", default: "More")
    end
  end
end
