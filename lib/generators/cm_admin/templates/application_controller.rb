module CmAdmin
  class ApplicationController < ActionController::Base
    include Authentication

    before_action :authenticate_user!
    layout "catalyst"
    helper CmAdmin::ViewHelpers
  end
end
