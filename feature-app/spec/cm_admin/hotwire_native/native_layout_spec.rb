require "rails_helper"

RSpec.describe "Hotwire Native layout", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Native Card Form", user:) }

  before { login_as(user) }

  context "inside the app" do
    before { driven_by :selenium_chrome_hotwire_native }

    it "hides the sidebar and the page title the native navigation bar already shows" do
      visit "/cm_admin/demo_forms"

      expect(page).to have_css("html[data-hotwire-native]", visible: :all)
      expect(page).to have_css(".cm-sidebar", visible: :hidden)
      expect(page).to have_css(".entity-header h4", visible: :hidden)
    end

    it "shows each record as a card with labelled values" do
      visit "/cm_admin/demo_forms"

      card = find("tr#row-#{demo_form.id}")
      expect(card).to have_css("td[data-label='Name']", text: "Native Card Form")
      expect(page).to have_css(".index-table thead", visible: :hidden)
    end
  end

  context "in a browser" do
    it "keeps the web layout" do
      visit "/cm_admin/demo_forms"

      expect(page).to have_no_css("html[data-hotwire-native]", visible: :all)
      expect(page).to have_css(".cm-sidebar", visible: :visible)
      expect(page).to have_css(".index-table thead", visible: :visible)
    end
  end
end
