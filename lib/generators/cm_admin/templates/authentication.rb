module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :check_current_user
    before_action :store_requested_location, unless: -> { user_signed_in? }
  end

  private

  def check_current_user
    return unless current_user

    Current.user = current_user
  end

  def store_requested_location
    return if request.xhr? || request.format.json?
    return if devise_controller?

    store_location_for(:user, request.fullpath)
  end
end
