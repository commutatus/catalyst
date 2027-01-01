require "rails_helper"

RSpec.describe "Mounting Catalyst at a custom path", type: :request do
  let(:role) { nil }

  before do
    # Signs in first: the feature app's roles default to a path under its own mount.
    catalyst_sign_in(**{role:}.compact)
    Rails.application.routes.draw do
      devise_for :users
      mount Catalyst::Engine => "/backoffice"
    end
  end

  after { Rails.application.reload_routes! }

  it "serves the admin there and points its links to it" do
    get "/backoffice/demo_forms"

    expect(response).to have_http_status(:ok)
    links = Nokogiri::HTML(response.body).css("a[href]").pluck("href")
    expect(links).to include("/backoffice/demo_forms")
    expect(links.grep(%r{\A/catalyst(/|\z)})).to be_empty
  end

  it "no longer serves the default path" do
    expect { get "/catalyst/demo_forms" }.to raise_error(ActionController::RoutingError)
  end

  context "when the user's role has no permissions" do
    let(:role) { catalyst_role }

    it "redirects to the access denied page there" do
      get "/backoffice/demo_forms"

      expect(response).to redirect_to("/backoffice/access-denied")
    end
  end
end
