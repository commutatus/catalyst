module Catalyst
  class RequestsController < ResourceController
    helper Catalyst::CustomHelper

    def options
      run_action(Catalyst::Actions::Requests::Options, params)
    end
  end
end
