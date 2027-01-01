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

  describe "the sidebar link" do
    let(:link) { Nokogiri::HTML(response.body).at_css(".profile-popup a[href$='/sidekiq']") }

    let!(:user) { catalyst_sign_in }

    it "is hidden when the user can't open the dashboard" do
      get "/catalyst/demo_forms"

      expect(response).to have_http_status(:ok)
      expect(link).to be_nil
    end

    context "when the user can open the dashboard" do
      before { user.ct_role.update!(is_sidekiq_enabled: true) }

      it "opens it with a full page load" do
        get "/catalyst/demo_forms"

        expect(link.text.strip).to eq("Background Jobs")
        expect(link["href"]).to eq("/catalyst/sidekiq")
        expect(link["data-turbo"]).to eq("false")
      end

      it "follows the path Catalyst is mounted at" do
        allow(Catalyst::Engine).to receive(:mount_path).and_return("/backoffice")

        get "/catalyst/demo_forms"

        expect(link["href"]).to eq("/backoffice/sidekiq")
      end
    end
  end
end
