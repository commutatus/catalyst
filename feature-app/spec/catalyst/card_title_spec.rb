# spec/system/card_title_spec.rb
require "rails_helper"

RSpec.describe "Card Title", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Alpha Card", status: :published, user: user) }
  let!(:constant) { FactoryBot.create(:constant, name: "Beta Constant") }

  before do
    login_as(user)
  end

  describe "explicit card_title column (card view)" do
    it "renders the card_title column as the card title" do
      visit "/catalyst/demo_forms?view_type=card"

      within(".item-card", match: :first) do
        expect(page).to have_css("h6.card-title", text: "Alpha Card")
        expect(page).to have_css("h6.card-title", count: 1)
      end
    end
  end

  describe "kanban toggle" do
    it "shows the kanban view toggle on the index toolbar" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css('[data-behaviour="kanban-view"]')
    end

    it "renders the view mode toggles as buttons and switches view on click" do
      visit "/catalyst/demo_forms"

      within(".view-modes-group") do
        expect(page).to have_css('button.btn-ghost.active-view-mode[data-behaviour="table-view"][aria-pressed="true"]')
        expect(page).to have_css('button.btn-ghost[data-behaviour="kanban-view"][aria-pressed="false"]')
        find('button[data-behaviour="kanban-view"]').click
      end

      expect(page).to have_current_path(/view_type=kanban/)
      expect(page).to have_css('button.active-view-mode[data-behaviour="kanban-view"][aria-pressed="true"]')
    end
  end

  describe "explicit card_title column (kanban view)" do
    it "renders the card_title column as the kanban card title" do
      FactoryBot.create(:demo_form, name: "Kanban Card", status: :draft, user: user)
      visit "/catalyst/demo_forms?view_type=kanban"

      within(".kanban-list", match: :first) do
        within(".item-card", match: :first) do
          expect(page).to have_css("h6.card-title", text: "Kanban Card")
          expect(page).to have_css("h6.card-title", count: 1)
        end
      end
    end
  end

  describe "fallback to first column" do
    it "uses the first column as the card title when no card_title is set" do
      visit "/catalyst/constants?view_type=card"

      within(".item-card", match: :first) do
        expect(page).to have_css("h6.card-title", text: "Beta Constant")
        expect(page).to have_css("h6.card-title", count: 1)
      end
    end
  end
end
