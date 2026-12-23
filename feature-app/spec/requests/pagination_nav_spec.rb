require "rails_helper"

RSpec.describe "Pagination nav", type: :request do
  def nav = Nokogiri::HTML(response.body).at_css("nav.pagination-actions")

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

  describe "with keynav pagination" do
    def page_ids
      Nokogiri::HTML(response.body).css("tbody tr[data-id], tbody tr a[href*='/catalyst/demo_forms/']").filter_map { _1["href"]&.split("/")&.last }.uniq
    end

    def page_param(page, update, cutoff_key: "browser")
      _id, _root, _key, last, splice = update
      cutoffs = [nil]
      cutoffs[splice[0], splice[1]] = splice[2..] if splice
      Pagy::B64.urlsafe_encode(JSON.dump([cutoff_key, "store", page, last, cutoffs[page - 1], cutoffs[page], cutoffs[page + 1]]))
    end

    before { allow(Catalyst.config).to receive(:keynav_pagination).and_return(true) }

    it "marks the nav for the pagy script and keeps the count text" do
      get "/catalyst/demo_forms", params: {per_page: 10}

      expect(Pagy::B64.decode(nav["data-pagy"])).to start_with('["k"')
      expect(Nokogiri::HTML(response.body).at_css(".count-text").text).to match(/Showing 1 to 10 out of \d+/)
    end

    it "serves the second page from the cutoff of the first" do
      get "/catalyst/demo_forms", params: {per_page: 10}
      first_page_ids = page_ids
      update = JSON.parse(Pagy::B64.decode(nav["data-pagy"]))[1]
      cookies["pagy"] = "browser"

      get "/catalyst/demo_forms", params: {per_page: 10, page: page_param(2, update)}

      expect(page_ids).not_to be_empty
      expect(page_ids & first_page_ids).to be_empty
    end

    %w[Asia/Kolkata America/New_York].each do |zone|
      it "pages without skipping or repeating rows when Time.zone is #{zone}" do
        allow(Time).to receive(:zone).and_return(ActiveSupport::TimeZone[zone])
        ids = []
        update = nil
        4.times do |index|
          get "/catalyst/demo_forms", params: {per_page: 10}.merge(index.zero? ? {} : {page: page_param(index + 1, update)})
          cookies["pagy"] = "browser"
          ids << page_ids
          update = JSON.parse(Pagy::B64.decode(nav["data-pagy"]))[1]
        end

        expect(ids.flatten.size).to eq(40)
        expect(ids.flatten.uniq.size).to eq(40)
      end
    end
  end
end
