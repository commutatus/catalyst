require "rails_helper"

RSpec.describe "Hotwire Native path configuration endpoint", type: :request do
  it "serves the configuration without signing in" do
    get "/cm_admin/hotwire_native/ios"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body.dig("settings", "tabs").first["path"]).to eq("/cm_admin/demo_forms")
  end

  it "serves each platform its own rules" do
    get "/cm_admin/hotwire_native/android.json"

    expect(response.parsed_body["rules"].first.dig("properties", "uri")).to eq("hotwire://fragment/web")
  end

  it "has no route for other platforms" do
    get "/cm_admin/hotwire_native/windows"

    expect(response).to have_http_status(:not_found)
  end
end
