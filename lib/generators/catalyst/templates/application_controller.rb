module Catalyst
  class ApplicationController < ActionController::Base
    include Authentication
    include Catalyst::RequiresAuthentication

    layout "catalyst"
    helper Catalyst::ViewHelpers
  end
end
