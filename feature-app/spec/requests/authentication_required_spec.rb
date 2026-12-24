require "rails_helper"

RSpec.describe "Authentication required by the engine", type: :request do
  include Warden::Test::Helpers

  after { Warden.test_reset! }

  describe "signed-out requests" do
    it "redirects a resource page to sign in" do
      get "/catalyst/demo_forms"

      expect(response).to redirect_to("http://www.example.com/users/sign_in")
    end

    it "redirects an export to sign in" do
      post "/catalyst/send_export_email", params: {class_name: "DemoForm"}

      expect(response).to redirect_to("http://www.example.com/users/sign_in")
    end

    it "redirects global search to sign in" do
      get "/catalyst/global_search", params: {query: "a"}

      expect(response).to redirect_to("http://www.example.com/users/sign_in")
    end
  end

  it "covers every engine controller that inherits from Catalyst::ApplicationController" do
    Rails.autoloaders.main.eager_load_dir(Catalyst::Engine.root.join("app/controllers/catalyst").to_s)
    controllers = Catalyst::ApplicationController.descendants.select(&:name)

    expect(controllers).to include(Catalyst::ResourceController, Catalyst::ExportsController)
    expect(controllers).to all(be < Catalyst::RequiresAuthentication)
  end
end
