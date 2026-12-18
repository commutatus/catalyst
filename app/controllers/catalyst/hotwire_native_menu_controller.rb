module Catalyst
  # The page behind the app's "More" tab: the sidebar as a full-screen list.
  #
  # Built with `Class.new`, as the model controllers are: a class Rails sees inside the engine's
  # namespace only gets the engine's route helpers, and the layout links to the host app's (sign out, root).
  HotwireNativeMenuController = Class.new(ApplicationController) do
    include Catalyst::RequiresAuthentication

    helper Catalyst::ViewHelpers
    helper ::LocalTimeHelper

    before_action { Catalyst::Authorization.load_permissions }

    def show
      @page_title = t("catalyst.hotwire_native.more", default: "More")
    end
  end
end
