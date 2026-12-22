# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    layout "ct_session"
    helper Catalyst::ViewHelpers

    include Catalyst::OtpSessions
    include Catalyst::SendsContentSecurityPolicy

    rate_limit to: 60, within: 1.minute

    before_action :authenticate_user!, only: :update_password

    def reset_password_email
      @identifier = params[:identifier].presence || params[:email].presence
    end

    def send_reset_password_email
      redirect_path = current_user.present? ? request.referer : new_user_session_path
      result = Catalyst::Auth::RequestPasswordReset.call(identifier: identifier_value)

      case result[:reason]
      when :issued
        trigger_reset_password_email(result[:user])
        flash[:notice] = "We've sent you a password reset link. Check your email to continue."
      when :throttled
        flash[:alert] = "You have already requested a password reset. Please check your email for the reset link."
      else
        flash[:alert] = "We couldn't find an account with that email. Please check and try again."
      end

      redirect_to redirect_path
    end

    def update_password
      result = Catalyst::Auth::ChangePassword.call(
        user: current_user,
        current_password: params[:current_password],
        password: params[:password],
        password_confirmation: params[:password_confirmation]
      )

      bypass_sign_in(current_user) if result[:success]

      respond_to do |format|
        format.json { render json: result.slice(:success, :message), status: result[:success] ? :ok : :unprocessable_entity }
        format.turbo_stream do
          next redirect_back_or_to("/", notice: result[:message], status: :see_other) if result[:success]

          render turbo_stream: turbo_stream.replace("change-password-error", partial: "layouts/change_password_error", locals: {message: result[:message]}),
            status: :unprocessable_entity
        end
        format.html do
          flash_key = result[:success] ? :notice : :alert
          redirect_back_or_to "/", flash_key => result[:message], :status => :see_other
        end
      end
    end

    private

    def trigger_reset_password_email(user)
      body = <<~HTML
        <p>Hi #{user.respond_to?(:full_name) ? user.full_name : user.email},</p>
        <p>We received a request to reset your password for your <strong>#{Rails.application.config.x.project_settings.name}</strong> account.</p>
        <p>Click the button below to set a new password:</p>
        <a style="text-decoration: none; color: #fff;" href="#{edit_user_password_url(reset_password_token: user.reset_password_token)}">
          <div style="border: none; background: #0D6EFD; padding: 16px 32px; width: fit-content; border-radius: 5px;">Reset Password</div>
        </a>
        <p>This link will expire in <strong>30 minutes</strong> for your security.</p>
        <p>If you didn't request this change, you can safely ignore this email — your password will remain the same.</p>
      HTML
      Catalyst.send_email(
        to: user.email,
        subject: "Reset your password",
        body:
      )
    end
  end
end
