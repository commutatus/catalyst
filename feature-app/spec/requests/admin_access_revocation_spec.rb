require "rails_helper"

RSpec.describe "Admin access at sign-in and in open sessions", type: :request do
  let!(:user) { FactoryBot.create(:user, password: "ValidPass1!", password_confirmation: "ValidPass1!") }
  let(:sign_in_url) { "http://www.example.com/users/sign_in" }

  before { allow(Catalyst).to receive(:send_email) }

  def revoke_access
    allow_any_instance_of(User).to receive(:can_access_admin_panel?).and_return(false)
  end

  def sign_in_with_password(headers: {})
    post "/validate_credentials", params: {identifier: user.email, password: "ValidPass1!"}, headers:
  end

  def signed_in?
    get "/catalyst/users"
    response.location != sign_in_url
  end

  context "with password sign-in" do
    before { allow(Catalyst.config).to receive(:auth_method).and_return(:password) }

    it "signs in a user with access" do
      sign_in_with_password

      expect(signed_in?).to be true
    end

    it "refuses a user without access, with the same message as a wrong password" do
      revoke_access

      sign_in_with_password

      expect(flash[:alert]).to eq("Invalid password")
      expect(signed_in?).to be false
    end

    it "ends an open session on the next request once access is revoked" do
      sign_in_with_password
      expect(signed_in?).to be true

      revoke_access

      expect(signed_in?).to be false
      expect(flash[:alert]).to eq("This account doesn't match our records. Please contact your admin for help.")
    end

    it "clears the remember-me cookie once access is revoked" do
      sign_in_with_password(headers: {"User-Agent" => "Catalyst iOS; Hotwire Native"})
      expect(cookies["remember_user_token"]).to be_present

      revoke_access

      expect(signed_in?).to be false
      expect(cookies["remember_user_token"]).to be_blank
    end

    it "doesn't sign in from a remember-me cookie alone once access is revoked" do
      sign_in_with_password(headers: {"User-Agent" => "Catalyst iOS; Hotwire Native"})
      cookies.delete(Rails.application.config.session_options[:key])

      revoke_access

      expect(signed_in?).to be false
    end
  end

  context "with OTP sign-in" do
    before { allow(Catalyst.config).to receive(:auth_method).and_return(:otp) }

    it "refuses a user without access who has a valid OTP" do
      user.otp_requests.create!(otp: "123456", status: :created)
      revoke_access

      post "/validate_credentials", params: {identifier: user.email, otp: "123456"}

      expect(flash[:alert]).to eq("Invalid OTP")
      expect(signed_in?).to be false
    end

    it "doesn't resend an OTP to a user without access" do
      revoke_access

      expect { get "/resend_otp", params: {identifier: user.email} }.not_to change(Catalyst::OtpRequest, :count)

      expect(flash[:alert]).to eq("User not found.")
    end
  end

  describe "Devise account status" do
    it "keeps Devise's own inactive message for a user with access" do
      expect(user).to be_active_for_authentication
      expect(user.inactive_message).to eq(:inactive)
    end
  end
end
