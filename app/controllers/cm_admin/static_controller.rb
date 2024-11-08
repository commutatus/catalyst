module CmAdmin
  class StaticController < ::ActionController::Base
    layout 'static'

    def dashboard; end

    def index
      redirect_to current_user&.cm_role&.default_redirect_path || '/users/sign_in'
    end

    def error_403; end
  end
end
