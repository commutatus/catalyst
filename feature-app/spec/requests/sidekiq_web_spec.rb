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

  it "redirects to the access-denied page when the user's role lacks the Sidekiq permission" do
    login_as(user, scope: :user)

    get "/sidekiq"

    expect(response).to redirect_to("/catalyst/access-denied")
  end

  it "serves the dashboard when the user's role has the Sidekiq permission" do
    # Sidekiq's own pages need Redis, which CI doesn't run: this checks that the request reaches Sidekiq::Web.
    allow(Sidekiq::Web).to receive(:call).and_return([200, {"content-type" => "text/plain"}, ["Sidekiq dashboard"]])
    FactoryBot.create(:ct_permission, ct_role: user.ct_role, ar_model_name: "Sidekiq", action_name: "access_dashboard")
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

  it "saves the permission from the role's permissions form" do
    user.ct_role.update_permissions({"Sidekiq" => {"access_dashboard" => {"is_checked" => "1", "scope_name" => "all"}}})

    expect(Catalyst::SidekiqWeb.authorized?(user.reload)).to be(true)

    user.ct_role.update_permissions({"Sidekiq" => {"access_dashboard" => {"scope_name" => "all"}}})

    expect(Catalyst::SidekiqWeb.authorized?(user.reload)).to be(false)
  end
end
