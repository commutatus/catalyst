# spec/system/demo_forms_spec.rb
require "rails_helper"

RSpec.describe "DemoForms", type: :system do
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

  let(:tags) { [tag1, tag2] }
  let(:categories) { [category1, category2, category3] }

  it "fills and submits the demo form" do
    visit "/catalyst/demo_forms/new"

    expect(page).to have_selector("#new_demo_form")

    within "#new_demo_form" do
      fill_in "demo_form_name", with: "John Doe"
      fill_in "demo_form_age", with: 30
      fill_in "demo_form_price", with: 100.50

      select_combobox_option currency.name, "input[name='demo_form[currency_id]']"
    end
    click_progressive_next

    within "#new_demo_form" do
      select_combobox_options tags.map(&:name), "input[name='demo_form[tag_ids][]']"

      categories.each do |category|
        find("input[type='checkbox'][value='#{category.id}']").set(true)
      end
    end
    click_progressive_next

    within "#new_demo_form" do
      set_datepicker_date("demo_form_birth_date", "1990-01-01")
      set_datepicker_date("demo_form_last_login_at", "2023-05-01T12:45")
    end
    click_progressive_next
    click_progressive_next
    click_progressive_next

    within "#new_demo_form" do
      check "demo_form_is_active"
      check "demo_form_is_featured"

      choose user.full_name, allow_label_click: true
      choose("demo_form_preference_option_1")
    end
    click_progressive_next
    click_progressive_next

    within "#new_demo_form" do
      fill_in "demo_form_form_url", with: "https://example.com"
    end

    complete_progressive_form

    expect(page).to have_content("Demo Form was created.")
    expect(page).to have_content("John Doe")
    expect(page).to have_content("30")
    expect(page).to have_content("100.5")
    expect(page).to have_content(currency.name)
    expect(page).to have_content("01-01-1990")
    expect(page).to have_css('time[datetime="2023-05-01T12:45:00Z"]')

    expect(page).to have_content(user.full_name)
    expect(page).to have_content("View Form")
    expect(page).to have_content("Is Active\nYes")
    expect(page).to have_content("Is Featured\nYes")
    expect(page).to have_content(tags.map(&:name).join(", "))
    expect(page).to have_content(categories.map(&:name).join(", "))
    expect(page).to have_content("option_1")

    expect(DemoForm.last.name).to eq("John Doe")
  end

  it "discards the wizard and purges the draft" do
    visit "/catalyst/demo_forms"
    visit "/catalyst/demo_forms/new"

    within "#new_demo_form" do
      fill_in "demo_form_name", with: "John Doe"
      fill_in "demo_form_age", with: 30
    end

    accept_confirm do
      click_button "Discard"
    end

    expect(page).to have_current_path("/catalyst/demo_forms")
    expect(Catalyst::FormDraft.for_owner(user).count).to eq(0)
  end

  describe "index page" do
    let!(:demo_form1) do
      FactoryBot.create(:demo_form, name: "Test Form One", age: 25, email: "df1@example.com", currency: currency, user: user)
    end
    let!(:demo_form2) do
      FactoryBot.create(:demo_form, name: "Test Form Two", age: 30, email: "df2@example.com", currency: currency, user: user)
    end
    let!(:demo_form3) do
      FactoryBot.create(:demo_form, name: "Another Form", age: 35, email: "df3@example.com", currency: currency, user: user)
    end

    it "displays search input with correct placeholder" do
      visit "/catalyst/demo_forms"

      search_input = find(search_input_selector)
      expect(search_input).to be_present
      expect(search_input[:placeholder]).to eq("Search")
    end

    it "shows all demo forms when search input is cleared" do
      visit "/catalyst/demo_forms"

      search_index_for("Test Form")
      expect(page).not_to have_content("Another Form")

      search_index_for("")

      expect(page).to have_content("Test Form One")
      expect(page).to have_content("Test Form Two")
    end

    it "requires every word of a multi-word search to match" do
      visit "/catalyst/demo_forms"

      search_index_for("Form Two")

      expect(page).to have_content("Test Form Two")
      expect(page).not_to have_content("Test Form One")
      expect(page).not_to have_content("Another Form")
    end
  end
end
