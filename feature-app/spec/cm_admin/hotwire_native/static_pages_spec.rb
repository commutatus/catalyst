require "rails_helper"

RSpec.describe "Static pages in a Hotwire Native app", type: :request do
  let(:native_user_agent) { "Mozilla/5.0 (iPhone) Hotwire Native iOS; Turbo Native iOS;" }

  it "loads Turbo on the access denied page, which the app waits for before showing it" do
    get "/cm_admin/access-denied", headers: {"User-Agent" => native_user_agent}

    expect(response.body).to include('type="importmap"')
    expect(response.body).to include("data-hotwire-native")
  end

  it "keeps the access denied page script-free in a browser" do
    get "/cm_admin/access-denied"

    expect(response.body).not_to include('type="importmap"')
    expect(response.body).not_to include("data-hotwire-native")
  end
end
