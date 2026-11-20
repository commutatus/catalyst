module CmAdmin
  class StaticController < ::ActionController::Base
    rate_limit to: 300, within: 1.minute

    layout "static"

    def dashboard
    end

    def index
      redirect_to CmAdmin::Static::IndexRedirect.call(current_user:)
    end

    def error_403
    end
  end
end
