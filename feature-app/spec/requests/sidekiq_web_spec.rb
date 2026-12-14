require "rails_helper"

RSpec.describe "Sidekiq web UI", type: :request do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  let(:user) { FactoryBot.create(:user) }

  it "redirects signed-out visitors to sign in" do
    get "/sidekiq"

    expect(response).to have_http_status(:found)
    expect(response.location).to include("sign_in")
  end

  it "redirects to the access-denied page when the user's role has the Sidekiq Dashboard toggle off" do
    login_as(user, scope: :user)

    get "/sidekiq"

    expect(response).to redirect_to("/catalyst/access-denied")
  end

  it "serves the dashboard when the user's role has the Sidekiq Dashboard toggle on" do
    # Sidekiq's own pages need Redis, which CI doesn't run: this checks that the request reaches Sidekiq::Web.
    allow(Sidekiq::Web).to receive(:call).and_return([200, {"content-type" => "text/plain"}, ["Sidekiq dashboard"]])
    user.ct_role.update!(is_sidekiq_enabled: true)
    login_as(user, scope: :user)

    get "/sidekiq"

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("Sidekiq dashboard")
  end

  it "lets the user model override the check" do
    allowed = Struct.new(:can_access_sidekiq?).new(true)
    denied = Struct.new(:can_access_sidekiq?).new(false)

    expect(Catalyst::SidekiqWeb.authorized?(allowed)).to be(true)
    expect(Catalyst::SidekiqWeb.authorized?(denied)).to be(false)
  end

  it "denies access when the app hasn't run the is_sidekiq_enabled migration" do
    allow(user.ct_role).to receive(:has_attribute?).and_call_original
    allow(user.ct_role).to receive(:has_attribute?).with(:is_sidekiq_enabled).and_return(false)
    user.ct_role.is_sidekiq_enabled = true

    expect(Catalyst::SidekiqWeb.authorized?(user)).to be(false)
  end
end
