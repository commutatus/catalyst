require "rails_helper"

RSpec.describe "DemoForm Actions", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  let!(:currency) { FactoryBot.create(:constant, :currency, name: "USD") }
  let!(:tag1) { FactoryBot.create(:constant, :tag, name: "Important") }
  let!(:tag2) { FactoryBot.create(:constant, :tag, name: "Urgent") }
  let!(:category1) { FactoryBot.create(:constant, :category, name: "Category A") }
  let!(:category2) { FactoryBot.create(:constant, :category, name: "Category B") }
  let!(:category3) { FactoryBot.create(:constant, :category, name: "Category C") }

  describe "custom actions" do
    describe "modal display type with member route and patch verb" do
      let!(:draft_form) do
        FactoryBot.create(:demo_form, :draft, name: "Draft Form", age: 25,
          currency_id: currency.id, user_id: user.id)
      end

      it "opens modal when approve action is clicked" do
        visit "/catalyst/demo_forms"

        rows = all("tbody tr")
        draft_row = rows.find { |row| row.text.include?("Draft Form") }

        draft_row.hover
        draft_row.find(".btn-ghost[data-bs-toggle='menu']").click

        find(".popup-option", text: "Approve").click

        expect(page).to have_content("Approve Demo Form")
        expect(page).to have_content("Are you sure you want to approve this demo form?")
      end
    end

    describe "form_modal display type" do
      let!(:form) do
        FactoryBot.create(:demo_form, name: "Test Form", age: 28,
          currency_id: currency.id, user_id: user.id)
      end

      it "opens form modal when assign user action is clicked" do
        visit "/catalyst/demo_forms"

        rows = all("tbody tr")
        form_row = rows.find { |row| row.text.include?("Test Form") }

        form_row.hover
        form_row.find(".btn-ghost[data-bs-toggle='menu']").click
        find(".popup-option", text: "Assign User").click

        expect(page).to have_content("Select User")
        expect(page).to have_content("This will assign a new user to the demo form.")
      end

      it "displays user selection dropdown in modal" do
        visit "/catalyst/demo_forms"

        rows = all("tbody tr")
        form_row = rows.find { |row| row.text.include?("Test Form") }

        form_row.hover
        form_row.find(".btn-ghost[data-bs-toggle='menu']").click
        find(".popup-option", text: "Assign User").click

        expect(page).to have_css('input[name="demo_form[user_id]"][type="radio"]')
      end
    end

    describe "collection route" do
      before do
        FactoryBot.create_list(:demo_form, 3, currency_id: currency.id, user_id: user.id)
      end

      it "displays export all action as button on index page" do
        visit "/catalyst/demo_forms"

        expect(page).to have_button("Export All")
      end
    end
  end

  describe "icon styles" do
    let!(:inactive_form) do
      FactoryBot.create(:demo_form, name: "Inactive Form", age: 30, is_active: false,
        currency_id: currency.id, user_id: user.id)
    end

    it "displays icons with correct classes in dropdown" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Inactive Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click

      expect(page).to have_selector(".popup-option .fa-circle-check")
      expect(page).to have_selector(".popup-option .fa-power-off")
    end
  end

  describe "alert types in modals" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Test Form", age: 28,
        currency_id: currency.id, user_id: user.id)
    end

    it "displays info alert in assign user modal" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Assign User").click

      expect(page).to have_content("This will assign a new user to the demo form.")
    end

    it "displays warning alert in bulk status update modal" do
      FactoryBot.create_list(:demo_form, 2, currency_id: currency.id, user_id: user.id)
      visit "/catalyst/demo_forms"

      first('input[data-behaviour="bulk-action-checkbox"]').check
      expect(page).to have_selector(".bulk-action-bar:not(.hidden)")

      find(".bulk-action-bar [data-bs-toggle='menu']").click
      find(".bulk-action-item", text: "Update Status").click

      expect(page).to have_content("You are updating the status for multiple demo forms.")
    end
  end

  describe "display_type :modal with modal_configuration" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Test Form", age: 28,
        currency_id: currency.id, user_id: user.id)
    end

    it "displays modal title from modal_configuration" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Detailed View").click

      expect(page).to have_content("Demo Form Details")
    end
  end

  describe "display_type :form_modal with alert_box" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Test Form", age: 28,
        currency_id: currency.id, user_id: user.id)
    end

    it "displays form modal when quick_edit custom action is executed" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Quick Edit", match: :first).click

      expect(page).to have_content("Quick Edit Form")
    end

    it "displays alert_box in quick_edit custom action modal" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Quick Edit", match: :first).click

      expect(page).to have_content("Quickly edit form details")
    end

    it "displays form modal when quick_edit_page custom action is executed" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Quick Edit Page").click

      expect(page).to have_content("Quick Edit Form")
    end

    it "displays alert_box in quick_edit_page custom action modal" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Quick Edit Page").click

      expect(page).to have_content("Quickly edit form details")
    end

    it "displays form fields in quick_edit_page custom action modal" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Quick Edit Page").click

      expect(page).to have_field("demo_form[name]")
      expect(page).to have_css("input[name='demo_form[status]']", visible: :all)
    end
  end

  describe "display_type :button with display_name" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Test Form", age: 28, is_featured: false,
        currency_id: currency.id, user_id: user.id)
    end

    it "displays button action with display_name" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click

      expect(page).to have_selector(".popup-option", text: "Toggle Favorite")
    end
  end

  describe "display_type :page with partial" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Test Form", age: 28,
        currency_id: currency.id, user_id: user.id)
    end

    it "displays page when accessing via direct URL" do
      visit "/catalyst/demo_forms/#{form.id}/detailed_view_page"

      expect(page).to have_content("Demo Form Details")
    end

    it "displays page_description on page" do
      visit "/catalyst/demo_forms/#{form.id}/detailed_view_page"

      expect(page).to have_content("View detailed information about this demo form")
    end

    it "displays custom partial content" do
      visit "/catalyst/demo_forms/#{form.id}/detailed_view_page"

      expect(page).to have_content("Test Form")
      expect(page).to have_content("28")
    end
  end

  describe "verb :put and :delete" do
    describe "verb :put" do
      let!(:published_form) do
        FactoryBot.create(:demo_form, :published, name: "Published Form", age: 28,
          currency_id: currency.id, user_id: user.id)
      end

      it "opens modal when archive action is clicked" do
        visit "/catalyst/demo_forms"

        rows = all("tbody tr")
        published_row = rows.find { |row| row.text.include?("Published Form") }

        published_row.hover
        published_row.find(".btn-ghost[data-bs-toggle='menu']").click
        find(".popup-option", text: "Archive").click

        expect(page).to have_content("Archive Demo Form")
        expect(page).to have_content("Are you sure you want to archive this demo form?")
      end
    end

    describe "verb :delete" do
      let!(:form) do
        FactoryBot.create(:demo_form, name: "Test Form", age: 28, is_active: true,
          currency_id: currency.id, user_id: user.id)
      end

      it "opens modal when soft delete action is clicked" do
        visit "/catalyst/demo_forms"

        rows = all("tbody tr")
        form_row = rows.find { |row| row.text.include?("Test Form") }

        form_row.hover
        form_row.find(".btn-ghost[data-bs-toggle='menu']").click
        find(".popup-option", text: "Soft Delete").click

        expect(page).to have_content("Soft Delete Demo Form")
        expect(page).to have_content("This will mark the form as deleted")
      end
    end
  end

  describe "icon_style parameter" do
    let!(:form) do
      FactoryBot.create(:demo_form, name: "Test Form", age: 28,
        currency_id: currency.id, user_id: user.id)
    end

    it "applies custom icon style to action icon" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click

      using_wait_time(10) do
        styled_icon = find(".popup-option .fa-palette")
        expect(styled_icon).to be_present
      end
    end

    it "displays styled action in dropdown" do
      visit "/catalyst/demo_forms"

      rows = all("tbody tr")
      form_row = rows.find { |row| row.text.include?("Test Form") }

      form_row.hover
      form_row.find(".btn-ghost[data-bs-toggle='menu']").click

      expect(page).to have_selector(".popup-option", text: "Styled Action")
    end
  end
end
