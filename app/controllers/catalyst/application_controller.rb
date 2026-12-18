module Catalyst
  class ApplicationController < ::ActionController::Base
    include Catalyst::RequiresAuthentication

    rate_limit to: 300, within: 1.minute

    layout "catalyst"
  end
end
