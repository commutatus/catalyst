require "rails_helper"

RSpec.describe "Layout scripts", type: :request do
  let(:document) { Nokogiri::HTML(response.body) }

  def outside_hosts(urls)
    urls.compact.filter_map { |url| URI(url).host }.uniq
  end

  shared_examples "a page without outside scripts" do
    it "loads scripts, styles and modules from the app" do
      expect(response).to have_http_status(:ok)
      expect(outside_hosts(document.css("script[src]").pluck("src"))).to be_empty
      expect(outside_hosts(document.css("link[rel=stylesheet], link[rel=modulepreload]").pluck("href"))).to be_empty

      imports = JSON.parse(document.at_css("script[type=importmap]").text)["imports"]
      expect(outside_hosts(imports.values)).to be_empty
    end

    it "serves Font Awesome from the app's own assets" do
      expect(document.css("link[rel=stylesheet]").pluck("href")).to include(a_string_matching(%r{/catalyst/fontawesome}))
      expect(response.body).not_to include("fontawesome.com")
    end
  end

  describe "the sign-in page" do
    before { get "/users/sign_in" }

    it_behaves_like "a page without outside scripts"
  end

  describe "a signed-in page" do
    before do
      catalyst_sign_in
      get "#{Catalyst::Engine.mount_path}/demo_forms"
    end

    it_behaves_like "a page without outside scripts"

    it "loads the vendored Sortable" do
      expect(document.css("script[src*='Sortable.min']").size).to eq(1)
    end
  end

  describe "Google Tag Manager" do
    before { allow(Catalyst.config).to receive_messages(enable_tracking: true, gtm_container_id: container_id) }

    context "with a container ID" do
      let(:container_id) { "GTM-ABC1234" }

      it "loads that container" do
        get "/users/sign_in"

        expect(response.body).to include("'dataLayer','GTM-ABC1234'", "ns.html?id=GTM-ABC1234")
      end
    end

    context "without a container ID" do
      let(:container_id) { nil }

      it "loads nothing" do
        get "/users/sign_in"

        expect(response.body).not_to include("googletagmanager.com")
      end
    end
  end

  describe "inline scripts" do
    before do
      allow(Catalyst.config).to receive_messages(enable_tracking: true, gtm_container_id: "GTM-ABC1234")
      allow_any_instance_of(ActionDispatch::Request).to receive(:content_security_policy_nonce).and_return("test-nonce")
      catalyst_sign_in
      get "#{Catalyst::Engine.mount_path}/demo_forms"
    end

    it "carry the CSP nonce" do
      inline_scripts = document.css("script:not([src])")

      expect(inline_scripts).not_to be_empty
      expect(inline_scripts.pluck("nonce").uniq).to eq(["test-nonce"])
    end
  end
end
