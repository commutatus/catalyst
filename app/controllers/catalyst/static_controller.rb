module Catalyst
  class StaticController < ::ActionController::Base
    protect_from_forgery with: :exception

    include Catalyst::SendsContentSecurityPolicy

    rate_limit to: 300, within: 1.minute

    layout "static"

    def dashboard
    end

    def index
      redirect_to Catalyst::Static::IndexRedirect.call(current_user:)
    end

    def error_403
    end
  end
end
