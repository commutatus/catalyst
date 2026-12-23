require "rails_helper"

RSpec.describe "Pagination nav", type: :request do
  let(:nav) { Nokogiri::HTML(response.body).at_css("nav.pagination-actions") }

  before do
    catalyst_sign_in
    FactoryBot.create_list(:demo_form, 80)
  end

  it "links the neighbouring pages, marks the current page and shows a gap between far pages" do
    get "/catalyst/demo_forms", params: {per_page: 10, page: 5}

    expect(nav.at_css("a[rel=prev]")["href"]).to include("page=4")
    expect(nav.at_css("a[rel=next]")["href"]).to include("page=6")
    expect(nav.at_css("a.active").text).to eq("5")
    expect(nav.at_css("a.active")["data-turbo-frame"]).to eq("index_records")
    expect(nav.at_css(".gap").text).to eq("…")
  end

  it "disables the previous link on the first page" do
    get "/catalyst/demo_forms", params: {per_page: 10}

    expect(nav.at_css("a[rel=prev]")).to be_nil
    expect(nav.css("a.disabled").first["href"]).to eq("#")
    expect(nav.at_css("a.active").text).to eq("1")
  end

  it "keeps the other query params in the links" do
    get "/catalyst/demo_forms", params: {per_page: 10, status: ["draft"]}

    expect(nav.at_css("a[rel=next]")["href"]).to include("per_page=10", "status%5B%5D=draft")
  end

  it "renders an empty page past the last page" do
    get "/catalyst/demo_forms", params: {per_page: 10, page: 999}

    expect(response).to have_http_status(:ok)
  end
end
