require "rails_helper"

RSpec.describe "Hotwire Native layout", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Native Card Form", user:) }

  before { login_as(user) }

  context "inside the app" do
    before { driven_by :selenium_chrome_hotwire_native }

    it "hides the sidebar and the page title the native navigation bar already shows" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css("html[data-hotwire-native]", visible: :all)
      expect(page).to have_css(".ct-sidebar", visible: :hidden)
      expect(page).to have_css(".entity-header h4", visible: :hidden)
    end

    it "shows each record as a card with labelled values" do
      visit "/catalyst/demo_forms"

      card = find("tr#row-#{demo_form.id}")
      expect(card).to have_css("td[data-label='Name']", text: "Native Card Form")
      expect(page).to have_css(".index-table thead", visible: :hidden)
    end

    it "doesn't pin any card cell, which would send taps on the record link to other cells" do
      visit "/catalyst/demo_forms"

      positions = evaluate_script("[...document.querySelectorAll('tr#row-#{demo_form.id} td:not(.row-action-cell)')].map(td => getComputedStyle(td).position)")
      expect(positions.uniq).to eq(["static"])
    end

    it "keeps a card inside the screen when a value is long" do
      demo_form.update!(name: "Native Card Form #{"with a very long name " * 6}")
      visit "/catalyst/demo_forms"

      expect(evaluate_script("document.querySelector('tr#row-#{demo_form.id}').getBoundingClientRect().right <= window.innerWidth")).to be(true)
    end

    it "leaves no empty item in the header's actions menu" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css(".custom-action-dropdown .menu li", visible: :all)
      expect(evaluate_script("[...document.querySelectorAll('.custom-action-dropdown .menu li')].every(li => li.childElementCount > 0)")).to be(true)
    end

    it "scrolls index and show pages as a whole page" do
      visit "/catalyst/demo_forms"
      expect(evaluate_script("getComputedStyle(document.querySelector('#index_records')).overflowY")).to eq("visible")

      visit "/catalyst/demo_forms/#{demo_form.id}"
      expect(evaluate_script("getComputedStyle(document.querySelector('.show-page')).overflowY")).to eq("visible")
    end
  end

  context "on the More page" do
    before { driven_by :selenium_chrome_hotwire_native }

    it "signs the user out from the end of a list longer than the screen, once they confirm" do
      visit "/catalyst/hotwire_native/menu"
      find(".ct-native-menu__sign-out").click
      expect(page).to have_current_path("/catalyst/hotwire_native/menu")

      within("dialog#hotwireNativeLogout") { click_button "Logout" }

      expect(page).to have_current_path("/users/sign_in")
    end
  end

  context "in a browser" do
    it "keeps the web layout" do
      visit "/catalyst/demo_forms"

      expect(page).to have_no_css("html[data-hotwire-native]", visible: :all)
      expect(page).to have_css(".ct-sidebar", visible: :visible)
      expect(page).to have_css(".index-table thead", visible: :visible)
    end
  end
end
