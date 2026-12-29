require "rails_helper"

RSpec.describe Users::SessionsController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:user) do
    FactoryBot.create(:user, password: "ValidPass1!", password_confirmation: "ValidPass1!")
  end

  before do
    request.env["devise.mapping"] = Devise.mappings[:user]
    allow(Catalyst).to receive(:send_email)
    allow(Catalyst.config).to receive(:auth_method).and_return(:password)
  end

  describe "POST #validate_email" do
    before do
      allow(Catalyst.config).to receive(:auth_method).and_return(:otp)
    end

    it "runs the gem's catalyst_authenticatable strategy: creates an OTP request and redirects to the credentials step" do
      expect do
        post :validate_email, params: {identifier: user.email}
      end.to change(Catalyst::OtpRequest, :count).by(1)

      encoded = URI.encode_www_form_component(user.email)
      expect(response).to redirect_to("/sign_in_with_credentials?identifier=#{encoded}&email=#{encoded}")
      expect(user.otp_requests.last).to be_created
    end

    it "does not create an OTP request for an unknown account" do
      expect do
        post :validate_email, params: {identifier: "missing@example.com"}
      end.not_to change(Catalyst::OtpRequest, :count)
    end
  end

  describe "POST #validate_credentials" do
    it "signs in a user with valid password credentials" do
      post :validate_credentials, params: {identifier: user.email, password: "ValidPass1!"}

      expect(controller.current_user).to eq(user)
      expect(response).to have_http_status(:found)
      expect(flash[:success]).to eq("Logged in successfully")
    end

    it "rejects an invalid password" do
      post :validate_credentials, params: {identifier: user.email, password: "incorrect"}

      expect(controller.current_user).to be_nil
      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq("Invalid password")
    end

    it "remembers the user when password sign-in comes from a Hotwire Native app" do
      request.headers["User-Agent"] = "Catalyst iOS; Hotwire Native"

      post :validate_credentials, params: {identifier: user.email, password: "ValidPass1!"}

      expect(response.headers["Set-Cookie"].to_s).to include("remember_user_token=")
      expect(user.reload.remember_created_at).to be_present
      expect(User.serialize_from_cookie(*User.serialize_into_cookie(user))).to eq(user)
    end

    it "does not remember the user when password sign-in comes from a browser" do
      post :validate_credentials, params: {identifier: user.email, password: "ValidPass1!"}

      expect(response.headers["Set-Cookie"].to_s).not_to include("remember_user_token=")
      expect(user.reload.remember_created_at).to be_nil
    end

    context "with OTP authentication enabled" do
      before do
        allow(Catalyst.config).to receive(:auth_method).and_return(:otp)
      end

      it "signs in a user with a valid active OTP" do
        user.otp_requests.create!(otp: "123456", status: :created)

        post :validate_credentials, params: {identifier: user.email, otp: "123456"}

        expect(controller.current_user).to eq(user)
        expect(response).to have_http_status(:found)
        expect(flash[:success]).to eq("Logged in successfully")
        expect(user.otp_requests.last).to be_verified
      end

      it "rejects an invalid OTP" do
        user.otp_requests.create!(otp: "123456", status: :created)

        post :validate_credentials, params: {identifier: user.email, otp: "654321"}

        expect(controller.current_user).to be_nil
        expect(response).to have_http_status(:found)
        expect(flash[:alert]).to eq("Invalid OTP")
      end

      it "remembers the user when OTP sign-in comes from a Hotwire Native app" do
        user.otp_requests.create!(otp: "123456", status: :created)
        request.headers["User-Agent"] = "Catalyst Android; Hotwire Native"

        post :validate_credentials, params: {identifier: user.email, otp: "123456"}

        expect(response.headers["Set-Cookie"].to_s).to include("remember_user_token=")
        expect(user.reload.remember_created_at).to be_present
      end
    end
  end

  describe "GET #sign_in_with_credentials" do
    it "accepts either identifier or email as the displayed identifier" do
      get :sign_in_with_credentials, params: {identifier: user.email}

      expect(assigns(:identifier)).to eq(user.email)
    end
  end

  describe "GET #resend_otp" do
    it "reports an unknown account without creating an OTP request" do
      get :resend_otp, params: {identifier: "missing@example.com"}

      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq("User not found.")
      expect(Catalyst::OtpRequest.count).to eq(0)
    end

    it "creates and reports a new OTP for a known account" do
      expect do
        get :resend_otp, params: {identifier: user.email}
      end.to change(Catalyst::OtpRequest, :count).by(1)

      expect(flash[:success]).to eq("OTP has been resent.")
      expect(user.otp_requests.last).to be_created
      expect(user.otp_requests.last).to be_email
    end
  end

  describe "GET #reset_password_email" do
    render_views

    it "submits the form to the action that sends the email" do
      get :reset_password_email

      expect(response.body).to include('action="/send_reset_password_email"')
    end
  end

  describe "POST #send_reset_password_email" do
    it "sends a reset email and saves a reset token for an eligible account" do
      expect(Catalyst).to receive(:send_email).with(
        to: user.email,
        subject: "Reset your password",
        body: a_string_including(user.full_name)
      )

      post :send_reset_password_email, params: {identifier: user.email}

      expect(user.reload.reset_password_token).to be_present
      expect(user.reset_password_sent_at).to be_present
      expect(flash[:notice]).to include("sent you a password reset link")
    end

    it "does not reveal or send reset links for unknown accounts" do
      expect(Catalyst).not_to receive(:send_email)

      post :send_reset_password_email, params: {identifier: "missing@example.com"}

      expect(flash[:alert]).to include("couldn't find an account")
    end

    it "throttles repeated reset requests within five minutes" do
      user.update_columns(reset_password_token: "existing-token", reset_password_sent_at: 1.minute.ago)
      expect(Catalyst).not_to receive(:send_email)

      post :send_reset_password_email, params: {identifier: user.email}

      expect(user.reload.reset_password_token).to eq("existing-token")
      expect(flash[:alert]).to include("already requested a password reset")
    end
  end

  describe "POST #update_password" do
    before { sign_in user }

    it "rejects an incorrect current password" do
      post :update_password, format: :json, params: {
        current_password: "wrong",
        password: "NewPass1!",
        password_confirmation: "NewPass1!"
      }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["success"]).to be false
    end

    it "updates the password when the current password is valid" do
      post :update_password, format: :json, params: {
        current_password: "ValidPass1!",
        password: "NewPass1!",
        password_confirmation: "NewPass1!"
      }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["success"]).to be true
      expect(user.reload.valid_password?("NewPass1!")).to be true
    end

    context "when the change password form submits through Turbo" do
      render_views

      it "replaces the error alert with the reason" do
        post :update_password, format: :turbo_stream, params: {
          current_password: "wrong",
          password: "NewPass1!",
          password_confirmation: "NewPass1!"
        }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include('action="replace" target="change-password-error"')
        expect(response.body).to include(Catalyst::Auth::ChangePassword::INCORRECT_CURRENT_MESSAGE)
      end

      it "redirects back with a notice once the password is changed" do
        request.env["HTTP_REFERER"] = "http://test.host/catalyst/blog_posts"
        post :update_password, format: :turbo_stream, params: {
          current_password: "ValidPass1!",
          password: "NewPass1!",
          password_confirmation: "NewPass1!"
        }

        expect(response).to redirect_to("http://test.host/catalyst/blog_posts")
        expect(response).to have_http_status(:see_other)
        expect(flash[:notice]).to eq(Catalyst::Auth::ChangePassword::SUCCESS_MESSAGE)
      end
    end
  end
end
