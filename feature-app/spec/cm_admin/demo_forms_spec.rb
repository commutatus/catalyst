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
    visit "/cm_admin/demo_forms/new"

    expect(page).to have_selector("#new_demo_form")

    within "#new_demo_form" do
      fill_in "demo_form_name", with: "John Doe"
      fill_in "demo_form_age", with: 30
      fill_in "demo_form_price", with: 100.50

      select currency.name, from: "demo_form_currency_id"
    end
    click_progressive_next

    within "#new_demo_form" do
      tags.each do |tag|
        select tag.name, from: "demo_form_tag_ids"
      end

      categories.each do |category|
        find("input[type='checkbox'][value='#{category.id}']").set(true)
      end
    end
    click_progressive_next

    within "#new_demo_form" do
      set_flatpickr_date("demo_form_birth_date", "01-01-1990")
      set_flatpickr_date("demo_form_last_login_at", "01-05-2023 12:45")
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
    visit "/cm_admin/demo_forms"
    visit "/cm_admin/demo_forms/new"

    within "#new_demo_form" do
      fill_in "demo_form_name", with: "John Doe"
      fill_in "demo_form_age", with: 30
    end

    accept_confirm do
      click_button "Discard"
    end

    expect(page).to have_current_path("/cm_admin/demo_forms")
    expect(CtFormDraft.for_owner(user).count).to eq(0)
  end

  describe "form validation" do
    it "shows validation error when required fields are missing" do
      visit "/cm_admin/demo_forms/new"

      within "#new_demo_form" do
        fill_in "demo_form_age", with: 30
        select currency.name, from: "demo_form_currency_id"
      end

      click_progressive_next

      begin
        expect(page).to have_css(".is-invalid")
      rescue
        expect(page).to have_content("Name can't be blank")
      end
    end

    it "shows validation error when age is missing" do
      visit "/cm_admin/demo_forms/new"

      within "#new_demo_form" do
        fill_in "demo_form_name", with: "Test Form"
        select currency.name, from: "demo_form_currency_id"
      end

      click_progressive_next

      begin
        expect(page).to have_css(".is-invalid")
      rescue
        expect(page).to have_content("Age can't be blank")
      end
    end

    it "shows validation error for invalid URL format" do
      visit "/cm_admin/demo_forms/new"

      within "#new_demo_form" do
        fill_in "demo_form_name", with: "Test Form"
        fill_in "demo_form_age", with: 30
        select currency.name, from: "demo_form_currency_id"
      end

      navigate_to_progressive_field("form_url")

      within "#new_demo_form" do
        fill_in "demo_form_form_url", with: "invalid-url"
      end

      click_progressive_next

      begin
        expect(page).to have_css(".is-invalid")
      rescue
        expect(page).to have_content("Form url must be a valid URL")
      end
    end

    it "allows blank URL field" do
      visit "/cm_admin/demo_forms/new"

      within "#new_demo_form" do
        fill_in "demo_form_name", with: "Test Form"
        fill_in "demo_form_age", with: 30
        select currency.name, from: "demo_form_currency_id"
      end

      navigate_to_progressive_field("user_id")
      choose user.full_name, allow_label_click: true

      navigate_to_progressive_field("form_url")

      within "#new_demo_form" do
        fill_in "demo_form_form_url", with: ""
      end

      complete_progressive_form

      expect(page).to have_content("Test Form")
      expect(DemoForm.last.form_url).to be_empty
    end
  end

  describe "form field behaviors" do
    it "displays date picker with correct behaviour attribute" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("birth_date")

      date_field = find('input[name="demo_form[birth_date]"]', visible: false)
      expect(date_field["data-behaviour"]).to eq("date-only")
    end

    it "displays datetime picker with correct behaviour attribute" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("last_login_at")

      datetime_field = find('input[name="demo_form[last_login_at]"]', visible: false)
      expect(datetime_field["data-behaviour"]).to eq("date-time")
    end

    it "displays integer field with correct behaviour attribute" do
      visit "/cm_admin/demo_forms/new"

      integer_field = find('input[name="demo_form[age]"]')
      expect(integer_field["data-behaviour"]).to eq("integer-only")
    end

    it "displays decimal field with correct behaviour attribute" do
      visit "/cm_admin/demo_forms/new"

      decimal_field = find('input[name="demo_form[price]"]')
      expect(decimal_field["data-behaviour"]).to eq("decimal-only")
    end
  end

  describe "form submission" do
    it "navigates to show page after successful creation" do
      visit "/cm_admin/demo_forms/new"

      within "#new_demo_form" do
        fill_in "demo_form_name", with: "Test Form"
        fill_in "demo_form_age", with: 30
        select currency.name, from: "demo_form_currency_id"
      end

      navigate_to_progressive_field("user_id")
      choose user.full_name, allow_label_click: true

      complete_progressive_form

      expect(page).to have_current_path(%r{/cm_admin/demo_forms/\d+})
      expect(page).to have_content("Test Form")
    end

    it "stays on form page after validation error" do
      visit "/cm_admin/demo_forms/new"

      click_progressive_next

      expect(page).to have_current_path("/cm_admin/demo_forms/new")
      begin
        expect(page).to have_css(".is-invalid")
      rescue
        expect(page).to have_content("Name can't be blank")
      end
    end
  end

  describe "new field types" do
    it "shows validation error for invalid email" do
      visit "/cm_admin/demo_forms/new"

      within "#new_demo_form" do
        fill_in "demo_form_name", with: "Test Form"
        fill_in "demo_form_age", with: 30
        select currency.name, from: "demo_form_currency_id"
      end

      navigate_to_progressive_field("email")

      within "#new_demo_form" do
        fill_in "demo_form_email", with: "invalid-email"
      end
      page.execute_script("document.querySelector('#new_demo_form').submit()")

      begin
        expect(page).to have_css(".is-invalid")
      rescue
        expect(page).to have_content("Email is invalid")
      end
    end
  end

  describe "form field parameters" do
    it "displays placeholder text on decimal field" do
      visit "/cm_admin/demo_forms/new"

      price_field = find('input[name="demo_form[price]"]')
      expect(price_field[:placeholder]).to eq("Enter price")
    end

    it "displays placeholder text on date field" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("birth_date")

      date_field = find('input[name="demo_form[birth_date]"]', visible: false)
      expect(date_field[:placeholder]).to eq("Select birth date")
    end

    it "displays placeholder text on datetime field" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("last_login_at")

      datetime_field = find('input[name="demo_form[last_login_at]"]', visible: false)
      expect(datetime_field[:placeholder]).to eq("Select date and time")
    end

    it "displays placeholder text on color field" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("theme_color")

      color_field = find('input[name="demo_form[theme_color]"]')
      expect(color_field[:placeholder]).to eq("#000000")
    end

    it "displays helper text for price field" do
      visit "/cm_admin/demo_forms/new"

      expect(page).to have_content("Price in USD")
    end

    it "displays helper text for phone field" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("phone")

      expect(page).to have_content("Include country code")
    end

    it "displays helper text for URL field" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("form_url")

      expect(page).to have_content("Must be a valid URL")
    end

    it "sets default value for is_featured checkbox to unchecked" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("is_featured")

      checkbox_field = find('input[name="demo_form[is_featured]"][type="checkbox"]', visible: false)
      expect(checkbox_field).not_to be_checked
    end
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
      visit "/cm_admin/demo_forms"

      search_input = find(search_input_selector)
      expect(search_input).to be_present
      expect(search_input[:placeholder]).to eq("Search")
    end

    it "shows all demo forms when search input is cleared" do
      visit "/cm_admin/demo_forms"

      search_index_for("Test Form")
      expect(page).not_to have_content("Another Form")

      search_index_for("")

      expect(page).to have_content("Test Form One")
      expect(page).to have_content("Test Form Two")
    end

    it "requires every word of a multi-word search to match" do
      visit "/cm_admin/demo_forms"

      search_index_for("Form Two")

      expect(page).to have_content("Test Form Two")
      expect(page).not_to have_content("Test Form One")
      expect(page).not_to have_content("Another Form")
    end
  end
end
