# spec/system/display_if_spec.rb
require "rails_helper"

RSpec.describe "DisplayIf", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user, first_name: "Display", last_name: "Tester") }

  before do
    login_as(user)
  end

  describe "Default display_if behavior" do
    let!(:test_form) { DemoForm.create!(name: "Test Form", age: 25, is_active: true, status: :published, user: user) }

    it "shows elements where display_if is not present (default)" do
      visit "/catalyst/demo_forms/#{test_form.id}"

      expect(page).to have_content("ID")
      expect(page).to have_content(test_form.id)
      expect(page).to have_content("Name")
      expect(page).to have_content("Test Form")
      expect(page).to have_content("Status")
      expect(page).to have_content("PUBLISHED")
    end
  end

  describe "Show page field display_if" do
    let!(:active_form) { DemoForm.create!(name: "Active Form", age: 25, is_active: true, status: :published, user: user, price: 99.99) }
    let!(:inactive_form) { DemoForm.create!(name: "Inactive Form", age: 30, is_active: false, status: :draft, user: user, price: 88.88) }

    it "shows price field when is_active is true" do
      visit "/catalyst/demo_forms/#{active_form.id}"

      expect(page).to have_css(".card-info__label", exact_text: "Price")
      expect(page).to have_content("99.99")
    end

    it "hides price field when is_active is false" do
      visit "/catalyst/demo_forms/#{inactive_form.id}"
      expect(page).to_not have_css(".card-info__label", exact_text: "Price")
      expect(page).to_not have_content("88.88")
    end
  end

  describe "Show page tab display_if" do
    let!(:active_form) { DemoForm.create!(name: "Active Form", age: 25, is_active: true, status: :published, user: user) }
    let!(:inactive_form) { DemoForm.create!(name: "Inactive Form", age: 30, is_active: false, status: :draft, user: user) }

    it "shows constant maps tab on show page" do
      visit "/catalyst/demo_forms/#{active_form.id}"

      expect(page).to have_css("ul.tabs a.menu-item", text: "Constant Maps", visible: :all)
    end

    it "hides constant maps tab on show page" do
      visit "/catalyst/demo_forms/#{inactive_form.id}"

      expect(page).to have_no_css("ul.tabs a.menu-item", text: "Constant Maps", visible: :all)
    end
  end

  describe "Show page section display_if" do
    let!(:active_form) { DemoForm.create!(name: "Active Form", age: 25, is_active: true, status: :published, user: user) }
    let!(:inactive_form) { DemoForm.create!(name: "Inactive Form", age: 30, is_active: false, status: :draft, user: user) }

    it "shows section content when conditions are met" do
      visit "/catalyst/demo_forms/#{active_form.id}"

      expect(page).to have_content("Active Section")
    end

    it "renders page correctly for different record states" do
      visit "/catalyst/demo_forms/#{inactive_form.id}"

      expect(page).to_not have_content("Active Section")
    end
  end

  describe "Edit form field display_if" do
    let!(:active_form) { DemoForm.create!(name: "Active Form", age: 25, is_active: true, status: :published, user: user, description: "Test description") }
    let!(:inactive_form) { DemoForm.create!(name: "Inactive Form", age: 30, is_active: false, status: :draft, user: user, description: "Another description") }

    it "shows description field when is_active is true" do
      visit "/catalyst/demo_forms/#{active_form.id}/edit"

      navigate_to_progressive_field("description")
      description_field = page.find("textarea[name='demo_form[description]']")
      expect(description_field).to be_present
    end

    it "hides description field when is_active is false" do
      visit "/catalyst/demo_forms/#{inactive_form.id}/edit"
      navigate_to_progressive_step(3)
      expect(page).to have_no_selector("textarea[name='demo_form[description]']")
    end
  end
end
