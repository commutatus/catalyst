module CmAdmin
  class StaticController < ::ActionController::Base
    include CmAdmin::ApplicationHelper
    helper CmAdmin::ViewHelpers
    
    layout 'static'
    
    REQUIRED_KEYS = ['id', 'email', 'first_name', 'last_name', 'cm_role_id'].freeze

    def dashboard; end

    def info
      @system_info = system_info
      @browser_details = browser_info
      @session_data = session.to_h
      @current_user_info = current_user&.attributes&.filter { |k, _| k.in?(REQUIRED_KEYS) }
    end

    def index
      fallback_path = current_user.present? ? "#{CmAdmin::Engine.mount_path}/users" : '/users/sign_in'
      redirect_path = current_user&.cm_role&.default_redirect_path || fallback_path
      redirect_to redirect_path
    end

    def error_403; end
  end
end