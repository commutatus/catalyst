module CmAdmin
  class ApplicationController < ::ActionController::Base
    include ErrorHandler

    layout 'cm_admin'
  end
end
