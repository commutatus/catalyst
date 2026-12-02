module Catalyst
  # The app's native HTTP client fetches this at launch, before anyone has signed in, so it answers
  # a signed-out caller instead of sending them to the sign-in page as other Catalyst controllers do.
  class HotwireNativeController < ::ActionController::Base
    protect_from_forgery with: :exception
    rate_limit to: 300, within: 1.minute

    helper Catalyst::ViewHelpers

    def path_configuration
      response.headers["Cache-Control"] = "no-store"
      render json: Catalyst::HotwireNative::PathConfiguration.new(platform: params[:platform], navigation:)
    end

    private

    def navigation
      user = current_user if respond_to?(:current_user, true)
      return if user.blank?

      ::Current.user = user
      Catalyst::Authorization.load_permissions
      helpers.navigation_entries
    end
  end
end
