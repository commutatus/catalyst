require "rails_helper"

RSpec.describe "Admin access in open sessions", type: :request do
  let!(:user) { FactoryBot.create(:user, password: "ValidPass1!", password_confirmation: "ValidPass1!") }
  let(:sign_in_url) { "http://www.example.com/users/sign_in" }

  before { allow(Catalyst.config).to receive(:auth_method).and_return(:password) }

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

  it "ends an open session on the next request once access is revoked" do
    sign_in_with_password
    expect(signed_in?).to be true

    revoke_access

    expect(signed_in?).to be false
    expect(flash[:alert]).to eq("This account doesn't match our records. Please contact your admin for help.")
  end

  it "doesn't sign in from a remember-me cookie once access is revoked" do
    sign_in_with_password(headers: {"User-Agent" => "Catalyst iOS; Hotwire Native"})
    expect(cookies["remember_user_token"]).to be_present
    cookies.delete(Rails.application.config.session_options[:key])

    revoke_access

    expect(signed_in?).to be false
  end
end
