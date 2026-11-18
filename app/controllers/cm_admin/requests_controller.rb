module CmAdmin
  class RequestsController < ResourceController
    helper CmAdmin::CustomHelper

    def options
      run_action(CmAdmin::Actions::Requests::Options, params)
    end
  end
end
