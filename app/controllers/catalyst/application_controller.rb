module Catalyst
  class ApplicationController < ::ActionController::Base
    protect_from_forgery with: :exception

    include Catalyst::RequiresAuthentication

    rate_limit to: 300, within: 1.minute

    layout "catalyst"
  end
end
