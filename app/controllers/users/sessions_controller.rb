# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    layout "cm_session"
    helper CmAdmin::ViewHelpers

    include CmAdmin::OtpSessions

    rate_limit to: 60, within: 1.minute

    before_action :authenticate_user!, only: :update_password

    def reset_password_email
      @identifier = params[:identifier].presence || params[:email].presence
    end

    def send_reset_password_email
      redirect_path = current_user.present? ? request.referer : new_user_session_path

      user = find_user_by_identifier

      unless user.present? && user.can_access_admin_panel?
        flash[:alert] = "We couldn't find an account with that email. Please check and try again."
        return redirect_to redirect_path
      end

      if user.reset_password_sent_at.present? && user.reset_password_sent_at > 5.minutes.ago
        flash[:alert] = "You have already requested a password reset. Please check your email for the reset link."
        return redirect_to redirect_path
      end

      user.update_columns(reset_password_sent_at: Time.current, reset_password_token: Devise.friendly_token(20))
      trigger_reset_password_email(user)

      flash[:notice] = "We've sent you a password reset link. Check your email to continue."
      redirect_to redirect_path
    end

    def update_password
      unless current_user.valid_password?(params[:current_password])
        return render json: {success: false, message: "The current password you entered is incorrect. Please try again."},
          status: :unprocessable_entity
      end

      if current_user.update(password: params[:password], password_confirmation: params[:password_confirmation])
        bypass_sign_in(current_user)
        render json: {success: true, message: "Password updated successfully."}
      else
        errors = current_user.errors.full_messages.join("<br>")
        render json: {success: false, message: errors}, status: :unprocessable_entity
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
      CmAdmin.send_email(
        to: user.email,
        subject: "Reset your password",
        body:
      )
    end
  end
end
