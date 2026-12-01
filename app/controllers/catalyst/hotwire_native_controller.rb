module Catalyst
  # The app fetches this before anyone signs in, so it is public; it only lists the models given a `mobile_tab`.
  class HotwireNativeController < ::ActionController::Base
    rate_limit to: 300, within: 1.minute

    def path_configuration
      render json: Catalyst::HotwireNative::PathConfiguration.new(platform: params[:platform])
    end
  end
end
