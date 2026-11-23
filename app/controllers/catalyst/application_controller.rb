module Catalyst
  class ApplicationController < ::ActionController::Base
    rate_limit to: 300, within: 1.minute

    layout "catalyst"
  end
end
