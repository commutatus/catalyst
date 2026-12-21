class ApplicationController < ActionController::Base
  protect_from_forgery with: :exception
  include ActiveStorage::SetCurrent

  def health_check
    render plain: "OK"
  end
end
