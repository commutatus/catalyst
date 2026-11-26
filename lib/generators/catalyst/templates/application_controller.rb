module Catalyst
  class ApplicationController < ActionController::Base
    include Authentication

    before_action :authenticate_user!
    layout "catalyst"
    helper Catalyst::ViewHelpers
  end
end
