require "rails_helper"

RSpec.describe "Table loading state", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    FactoryBot.create(:demo_form, name: "Alpha Loading", user:)
    FactoryBot.create(:demo_form, name: "Beta Loading", user:)
    login_as(user)
    visit "/catalyst/demo_forms?view_type=table"
    wait_for_stimulus_controller(".ct-index-page__table-container", "table-loading")
  end

  def record_requests(delay: 0)
    page.execute_script(<<~JS, delay)
      window.frameRequests = 0;
      window.loadingStates = [];
      const container = document.querySelector(".ct-index-page__table-container");
      new MutationObserver(() => window.loadingStates.push(container.dataset.tableLoading || "idle"))
        .observe(container, { attributes: true, attributeFilter: ["data-table-loading"] });
      const delay = arguments[0];
      document.addEventListener("turbo:before-fetch-request", (event) => {
        if (event.target.id !== "index_records") return;
        window.frameRequests += 1;
        if (!delay) return;
        event.preventDefault();
        setTimeout(() => event.detail.resume(), delay);
      });
    JS
  end

  it "shows the loading state, then the new rows" do
    record_requests
    search_index_for("Alpha Loading")

    expect(page).to have_no_css("tbody tr", text: "Beta Loading")
    expect(page).to have_css("tbody tr", text: "Alpha Loading")
    expect(page).to have_no_css("[data-table-loading]")
    expect(page.evaluate_script("window.loadingStates")).to eq(%w[loading loaded idle])
  end

  it "switches to skeleton rows when the request is slow" do
    record_requests(delay: 2500)
    search_box = find(search_input_selector)
    search_box.set("Alpha Loading")
    search_box.send_keys(:return)

    expect(page).to have_css("[data-table-loading='loading'] .table-loading-status", text: "Loading demo forms…")
    expect(page).to have_css("[data-table-loading='skeleton']")
    expect(page).to have_no_css("tbody tr", text: "Beta Loading")
    expect(page).to have_css("tbody tr", text: "Alpha Loading")
  end

  it "makes one request for filter changes in quick succession" do
    record_requests
    page.execute_script(<<~JS)
      import("catalyst/controllers/filter_controller").then(({ getFilteredData }) => {
        getFilteredData("search", "Loading");
        getFilteredData("search", "Beta Loading");
      });
    JS

    expect(page).to have_no_css("tbody tr", text: "Alpha Loading")
    expect(page).to have_css("tbody tr", text: "Beta Loading")
    expect(page.evaluate_script("window.frameRequests")).to eq(1)
  end

  it "drops a waiting filter request when a page visit starts" do
    record_requests
    page.execute_script(<<~JS)
      import("catalyst/controllers/filter_controller").then(({ getFilteredData }) => {
        getFilteredData("search", "Beta Loading");
        Turbo.visit("/catalyst/demo_forms?view_type=table");
        setTimeout(() => { window.debounceElapsed = true; }, 1000);
      });
    JS

    expect(page).to have_css("tbody tr", text: "Alpha Loading")
    Timeout.timeout(5) { sleep 0.05 until page.evaluate_script("window.debounceElapsed") }
    expect(page.evaluate_script("window.frameRequests")).to eq(0)
    expect(page).to have_css("tbody tr", text: "Alpha Loading")
  end
end
