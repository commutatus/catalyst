require "rails_helper"

RSpec.describe "Global search motion", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
    visit "/catalyst/demo_forms"
    wait_for_stimulus_controller("#globalSearchModal", "global-search")
  end

  # Presses a key and reads the search's state in the same task, before any
  # animation can finish.
  def press_and_inspect(key, ctrl: false)
    page.evaluate_script(<<~JS)
      (() => {
        window.dispatchEvent(new KeyboardEvent("keydown", { key: #{key.to_json}, ctrlKey: #{ctrl}, bubbles: true }));
        const search = document.querySelector("#globalSearchModal");
        const dialog = search.querySelector(".global-search__dialog");
        const backdrop = search.querySelector(".global-search__backdrop");
        return {
          display: search.style.display,
          animations: dialog.getAnimations().length + backdrop.getAnimations().length
        };
      })()
    JS
  end

  def search_display
    page.evaluate_script("document.querySelector('#globalSearchModal').style.display")
  end

  it "animates the search in and out" do
    opening = press_and_inspect("k", ctrl: true)
    expect(opening["display"]).to eq("block")
    expect(opening["animations"]).to be >= 2
    expect(page).to have_css(".global-search__input", visible: true)

    closing = press_and_inspect("Escape")
    expect(closing["display"]).to eq("block")
    expect(closing["animations"]).to be >= 2

    expect(page).to have_no_css(".global-search__dialog", visible: true)
    eventually { expect(search_display).to eq("none") }
  end

  it "stays open and keeps the query when reopened mid-close" do
    press_and_inspect("k", ctrl: true)
    find(".global-search__input").fill_in(with: "a")

    page.execute_script(<<~JS)
      const press = (key, ctrlKey = false) => window.dispatchEvent(new KeyboardEvent("keydown", { key, ctrlKey }));
      press("Escape");
      press("k", true);
    JS

    expect(page).to have_css(".global-search__dialog", visible: true)
    expect(search_display).to eq("block")
    expect(find(".global-search__input").value).to eq("a")
  end

  context "when the user prefers reduced motion" do
    before do
      page.driver.browser.execute_cdp(
        "Emulation.setEmulatedMedia",
        features: [{name: "prefers-reduced-motion", value: "reduce"}]
      )
    end

    # The emulation outlives the example in the shared browser session.
    after { page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: []) }

    it "opens and closes without animating" do
      expect(press_and_inspect("k", ctrl: true)["animations"]).to eq(0)
      expect(page).to have_css(".global-search__input", visible: true)

      press_and_inspect("Escape")
      expect(search_display).to eq("none")
    end
  end
end
