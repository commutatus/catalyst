require "rails_helper"

RSpec.describe "Platform setting edit page", type: :request do
  before do
    Catalyst::PlatformSetting.add_ct_default_settings
    catalyst_sign_in
  end

  it "lists a select setting's options from its definition" do
    setting = Catalyst::PlatformSetting.find_by!(name: "Login Layout")

    get "/catalyst/ct_platform_settings/#{setting.id}/edit"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("background_image", "split_screen")
  end
end
