module Catalyst
  class EmailUnsubscriptionsController < ::ActionController::Base
    include Catalyst::SendsContentSecurityPolicy

    layout "ct_session"
    helper Catalyst::ViewHelpers

    protect_from_forgery with: :exception

    before_action :load_unsubscribe_request

    def new
    end

    def create
      if params[:decision] == "unsubscribe"
        Catalyst::EmailUnsubscription.unsubscribe!(email: @email, email_purpose: @email_purpose, email_log_id: @email_log_id)
        @unsubscribed = true
      end

      render :done
    end

    private

    def load_unsubscribe_request
      payload = Catalyst::EmailUnsubscription.decode_token(params[:token])
      return render(:invalid, status: :not_found) unless payload && Catalyst::EmailUnsubscription.unsubscribable_purpose?(payload["email_purpose"])

      @token = params[:token]
      @email = payload["email"]
      @email_purpose = payload["email_purpose"]
      @email_log_id = payload["email_log_id"]
      @email_purpose_label = Catalyst::EmailUnsubscription.purpose_label(@email_purpose)
      @already_unsubscribed = Catalyst::EmailUnsubscription.unsubscribed_from?(email: @email, email_purpose: @email_purpose)
    end
  end
end
