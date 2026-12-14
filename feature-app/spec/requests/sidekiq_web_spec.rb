require "rails_helper"

RSpec.describe "Sidekiq web UI", type: :request do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  let(:user) { FactoryBot.create(:user) }

  it "redirects signed-out visitors to sign in" do
    get "/catalyst/sidekiq"

    expect(response).to have_http_status(:found)
    expect(response.location).to include("sign_in")
  end

  it "redirects to the access-denied page when the user's role has the Background jobs toggle off" do
    login_as(user, scope: :user)

    get "/catalyst/sidekiq"

    expect(response).to redirect_to("/catalyst/access-denied")
  end

  it "serves the dashboard when the user's role has the Background jobs toggle on" do
    # Sidekiq's own pages need Redis, which CI doesn't run: this checks that the request reaches Sidekiq::Web.
    allow(Sidekiq::Web).to receive(:call).and_return([200, {"content-type" => "text/plain"}, ["Sidekiq dashboard"]])
    user.ct_role.update!(is_sidekiq_enabled: true)
    login_as(user, scope: :user)

    get "/catalyst/sidekiq"

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("Sidekiq dashboard")
  end

  it "lets the user model override the check" do
    allowed = Struct.new(:can_access_sidekiq?).new(true)
    denied = Struct.new(:can_access_sidekiq?).new(false)

    expect(Catalyst::SidekiqWeb.authorized?(allowed)).to be(true)
    expect(Catalyst::SidekiqWeb.authorized?(denied)).to be(false)
  end
end
