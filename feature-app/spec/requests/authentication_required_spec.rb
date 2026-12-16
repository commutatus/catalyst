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

    it "redirects Swagger UI to sign in" do
      %w[/api-docs /api-docs/index.html].each do |path|
        get path

        expect(response).to redirect_to("http://www.example.com/users/sign_in")
      end
    end

    it "doesn't serve Swagger UI's scripts" do
      get "/api-docs/swagger-ui-bundle.js"

      expect(response).to be_unauthorized.or redirect_to("http://www.example.com/users/sign_in")
    end

    it "doesn't serve the OpenAPI file" do
      get "/api-docs/v1/swagger.yaml"

      expect(response).to be_unauthorized.or redirect_to("http://www.example.com/users/sign_in")
    end
  end

  describe "signed-in requests to the API docs" do
    before { login_as(FactoryBot.create(:user), scope: :user) }

    it "serves Swagger UI" do
      get "/api-docs/index.html"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("swagger-ui")
    end

    it "serves Swagger UI's scripts" do
      get "/api-docs/swagger-ui-bundle.js"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to include("javascript")
    end

    it "serves the OpenAPI file" do
      allow(File).to receive(:read).and_call_original
      allow(File).to receive(:read).with(Rails.root.join("swagger", "v1", "swagger.yaml")).and_return("openapi: 3.0.1")

      get "/api-docs/v1/swagger.yaml"

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq("openapi: 3.0.1")
    end
  end

  it "covers every engine controller that inherits from Catalyst::ApplicationController" do
    Rails.autoloaders.main.eager_load_dir(Catalyst::Engine.root.join("app/controllers/catalyst").to_s)
    controllers = Catalyst::ApplicationController.descendants.select(&:name)

    expect(controllers).to include(Catalyst::ResourceController, Catalyst::ExportsController)
    expect(controllers).to all(be < Catalyst::RequiresAuthentication)
  end
end
