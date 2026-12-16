require "rails_helper"

RSpec.describe Catalyst::RequiresAuthentication, type: :controller do
  controller(ActionController::Base) do
    include Catalyst::RequiresAuthentication

    def index = render(plain: "admin page")

    private

    def require_staff = head(:forbidden)
  end

  around do |example|
    config = Catalyst.config
    original = [config.authenticate_with, config.allow_unauthenticated]
    example.run
  ensure
    config.authenticate_with, config.allow_unauthenticated = original
  end

  it "calls authenticate_user! by default" do
    expect(Catalyst::Configuration.new.authenticate_with).to eq(:authenticate_user!)
    expect(Catalyst::Configuration.new.allow_unauthenticated).to be(false)
  end

  it "calls the configured method" do
    Catalyst.config.authenticate_with = :require_staff

    get :index

    expect(response).to have_http_status(:forbidden)
  end

  it "runs a configured proc in the controller" do
    Catalyst.config.authenticate_with = -> { head :unauthorized }

    get :index

    expect(response).to have_http_status(:unauthorized)
  end

  it "raises instead of serving the page when the method doesn't exist" do
    Catalyst.config.authenticate_with = :authenticate_missing!

    expect { get :index }.to raise_error(Catalyst::AuthenticationNotConfiguredError, /authenticate_missing!/)
  end

  it "raises when nothing is configured" do
    Catalyst.config.authenticate_with = nil

    expect { get :index }.to raise_error(Catalyst::AuthenticationNotConfiguredError)
  end

  it "serves the page when unauthenticated access is allowed explicitly" do
    Catalyst.config.allow_unauthenticated = true

    get :index

    expect(response.body).to eq("admin page")
  end
end
