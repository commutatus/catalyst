# spec/system/demo_form_field_inputs_spec.rb
require "rails_helper"

RSpec.describe "DemoForm Field Inputs", type: :system do
  include Warden::Test::Helpers

  let!(:admin_user) { FactoryBot.create(:admin_user, first_name: "Admin", last_name: "User") }
  let!(:other_user) { FactoryBot.create(:user, first_name: "Other", last_name: "User") }
  let!(:currency) { FactoryBot.create(:constant, :currency, name: "USD") }
  let!(:tag1) { FactoryBot.create(:constant, :tag, name: "Important") }
  let!(:tag2) { FactoryBot.create(:constant, :tag, name: "Urgent") }
  let!(:category1) { FactoryBot.create(:constant, :category, name: "Category A") }
  let!(:category2) { FactoryBot.create(:constant, :category, name: "Category B") }

  let!(:demo_form) do
    FactoryBot.create(:demo_form,
      name: "Test Form",
      age: 25,
      price: 99.99,
      user: other_user,
      currency:,
      tag_ids: [tag1.id],
      category_ids: [category1.id],
      status: :draft,
      description: "Test description",
      is_active: true,
      is_featured: false,
      birth_date: Date.new(2000, 1, 15),
      last_login_at: DateTime.new(2024, 3, 10, 14, 30, 0),
      preference: "option_1",
      form_url: "https://example.com")
  end

  before do
    login_as(admin_user)
  end

  describe "Text Input Fields" do
    context "String input type" do
      it "displays string input field with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        name_field = first("input[name='demo_form[name]']")
        expect(name_field).to be_present
        expect(name_field.value).to eq("Test Form")
      end

      it "accepts and saves string input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        first("input[name='demo_form[name]']").set("Updated Form Name", clear: :backspace)

        # The other name input lives on the "Field Parameter Examples" step; only the
        # current step's fields are in the DOM, so it has to be updated after navigating.
        navigate_to_progressive_step(7)
        first("input[name='demo_form[name]']").set("Updated Form Name", clear: :backspace)

        complete_progressive_form

        expect(page).to have_content("Demo Form was updated")
        expect(demo_form.reload.name).to eq("Updated Form Name")
      end
    end

    context "URL input field" do
      it "displays URL input field with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("form_url")

        url_field = find("input[name='demo_form[form_url]']")
        expect(url_field).to be_present
        expect(url_field.value).to eq("https://example.com")
      end

      it "accepts and saves URL input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("form_url")

        fill_in "demo_form[form_url]", with: "https://newexample.com", fill_options: {clear: :backspace}
        complete_progressive_form

        eventually { expect(demo_form.reload.form_url).to eq("https://newexample.com") }
      end
    end
  end

  describe "Numeric Input Fields" do
    context "Integer input type" do
      it "displays integer input field with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        age_field = find("input[name='demo_form[age]']")
        expect(age_field).to be_present
        expect(age_field.value).to eq("25")

        expect(age_field["data-behaviour"]).to eq("integer-only")
      end

      it "accepts and saves integer input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in "demo_form[age]", with: "30", fill_options: {clear: :backspace}
        complete_progressive_form

        eventually { expect(demo_form.reload.age).to eq(30) }
      end
    end

    context "Decimal input type" do
      it "displays decimal input field with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        price_field = find("input[name='demo_form[price]']")
        expect(price_field).to be_present
        expect(price_field.value).to eq("99.99")
        expect(price_field["data-behaviour"]).to eq("decimal-only")
      end

      it "accepts and saves decimal input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in "demo_form[price]", with: "149.50", fill_options: {clear: :backspace}
        complete_progressive_form

        eventually { expect(demo_form.reload.price).to eq(149.50) }
      end
    end
  end

  describe "Select Input Fields" do
    context "Single select input type" do
      it "displays single select dropdown with correct option selected" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        currency_select = find("select[name='demo_form[currency_id]']")
        expect(currency_select).to be_present
        expect(currency_select.value).to eq(currency.id.to_s)
      end

      it "accepts and saves single select input" do
        new_currency = FactoryBot.create(:constant, :currency, name: "EUR")
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        select "EUR", from: "demo_form[currency_id]"
        complete_progressive_form

        eventually { expect(demo_form.reload.currency_id).to eq(new_currency.id) }
      end
    end

    context "Multi select input type" do
      it "displays multi select dropdown with correct options selected" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("tag_ids")

        tag_select = page.all("select[name='demo_form[tag_ids][]']").first
        expect(tag_select).to be_present

        selected_options = tag_select.all("option[selected]").map(&:value)
        expect(selected_options).to include(tag1.id.to_s)
      end

      it "accepts and saves multi select input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("tag_ids")

        select "Important", from: "demo_form[tag_ids][]"
        select "Urgent", from: "demo_form[tag_ids][]"
        complete_progressive_form

        eventually { expect(demo_form.reload.tag_ids).to include(tag1.id, tag2.id) }
      end
    end
  end

  describe "Checkbox and Radio Input Fields" do
    context "Checkbox group input type" do
      it "displays checkbox group with correct options checked" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("category_ids")

        category_checkboxes = page.all("input[name='demo_form[category_ids][]'][type='checkbox']", visible: false)
        expect(category_checkboxes).not_to be_empty

        checked_category = find("input[value='#{category1.id}'][type='checkbox']")
        expect(checked_category).to be_checked
      end

      it "accepts and saves checkbox group input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("category_ids")

        check "Category B"

        complete_progressive_form

        eventually { expect(demo_form.reload.category_ids).to include(category1.id, category2.id) }
      end
    end

    context "Radio button group input type" do
      it "displays radio button group with correct option selected" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("user_id")

        user_radios = page.all("input[name='demo_form[user_id]'][type='radio']")
        expect(user_radios).not_to be_empty

        # find is unable to find the selected radio button, so this is a workaround
        selected_radio = page.all("input[name='demo_form[user_id]'][type='radio'][checked]").first
        expect(selected_radio).to_not be_nil
      end

      it "accepts and saves radio button group input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("user_id")

        # everything below is out of view port
        choose other_user.full_name, allow_label_click: true, exact: true
        complete_progressive_form

        eventually { expect(demo_form.reload.user_id).to eq(other_user.id) }
      end
    end

    context "Radio button input type" do
      it "displays radio button options with correct selection" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("preference")

        preference_radios = page.all("input[name='demo_form[preference]'][type='radio']")
        expect(preference_radios).not_to be_empty

        selected_preference = find("input[value='option_1'][type='radio']", visible: false)
        expect(selected_preference).to be_checked
      end

      it "accepts and saves radio button input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("preference")

        choose "Option 2", allow_label_click: true, exact: true
        complete_progressive_form

        eventually { expect(demo_form.reload.preference).to eq("option_2") }
      end
    end
  end

  describe "Boolean Input Fields" do
    context "Switch input type" do
      it "displays switch toggle with correct state" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("is_active")

        switch_field = find("input[name='demo_form[is_active]'][type='checkbox']", visible: false)
        expect(switch_field).to be_present
        expect(switch_field).to be_checked
      end

      it "toggles and saves switch input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("is_active")

        # Find and click the switch label or wrapper
        find("label", text: "Is Active").click
        complete_progressive_form

        eventually { expect(demo_form.reload.is_active).to eq(false) }
      end
    end

    context "Checkbox input type" do
      it "displays checkbox with correct state" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("is_featured")

        checkbox_field = find("input[name='demo_form[is_featured]'][type='checkbox']", visible: false)
        expect(checkbox_field).to be_present
        expect(checkbox_field).not_to be_checked
      end

      it "checks and saves checkbox input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("is_featured")

        check "Is Featured"
        complete_progressive_form

        eventually { expect(demo_form.reload.is_featured).to eq(true) }
      end
    end
  end

  describe "Date and Time Input Fields" do
    context "Date input type" do
      it "displays date input with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("birth_date")

        date_field = find("#demo_form_birth_date")
        expect(date_field["data-behaviour"]).to eq("date-only")
        expect(date_field.value).to eq("Jan 15, 2000")
        expect(find("input[name='demo_form[birth_date]']", visible: false).value).to eq("2000-01-15")
        expect(page.all("input[name='demo_form[birth_date]']", visible: false).count).to eq(1)
      end

      it "clears the date with the clear button" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"
        navigate_to_progressive_field("birth_date")

        find("#demo_form_birth_date").ancestor(".datepicker-wrapper").find(".datepicker-clear-btn").click

        expect(page).to have_field("demo_form_birth_date", with: "")
        expect(find("input[name='demo_form[birth_date]']", visible: false).value).to eq("")
      end

      it "limits the year range unless data-default-year-selector is set" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"
        year = Date.current.year
        date_limits = lambda do |field_id|
          page.evaluate_script(<<~JS)
            (() => {
              const config = bootstrap.Datepicker.getInstance(document.getElementById("#{field_id}"))._config;
              return [config.dateMin, config.dateMax];
            })()
          JS
        end

        navigate_to_progressive_field("birth_date")
        expect(date_limits.call("demo_form_birth_date")).to eq(["#{year - 50}-01-01", "#{year + 50}-12-31"])

        navigate_to_progressive_field("renewal_date")
        default_selector_field = find("#demo_form_renewal_date")
        expect(default_selector_field["data-behaviour"]).to eq("date-only")
        expect(default_selector_field["data-default-year-selector"]).to eq("true")
        expect(date_limits.call("demo_form_renewal_date")).to eq(["1900-01-01", "2199-12-31"])

        set_date("demo_form_renewal_date", "1945-05-08")
        expect(find("input[name='demo_form[renewal_date]']", visible: false).value).to eq("1945-05-08")
      end
    end

    context "DateTime input type" do
      it "displays datetime input with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("last_login_at")

        datetime_field = find("#demo_form_last_login_at")
        expect(datetime_field["data-behaviour"]).to eq("date-time")
        expect(datetime_field["data-datetime-format"]).to be_nil
        expect(datetime_field["data-timezone"]).to be_nil

        expect(datetime_field.value).to eq(
          demo_form.last_login_at.in_time_zone(browser_timezone).strftime("%b %-d, %Y, %-l:%M %p")
        )

        set_date("demo_form_last_login_at", "2023-05-01 12:45")
        expect(datetime_field.value).to eq("May 1, 2023, 12:45 PM")
        expect(find("input[name='demo_form[last_login_at]']", visible: false).value).to eq(utc_submitted(2023, 5, 1, 12, 45))
      end

      it "picks the time in the calendar's time panel" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("last_login_at")
        datetime_field = find("#demo_form_last_login_at")
        datetime_field.click

        calendar = find("[data-vc='calendar'] [data-vc='time']").ancestor("[data-vc='calendar']")
        hour = calendar.find("[data-vc-time-input='hour'] input")
        expect(hour.value).to eq(demo_form.last_login_at.in_time_zone(browser_timezone).strftime("%I"))

        calendar.find("[data-vc-time-range='hour'] input").set(16)

        local = demo_form.last_login_at.in_time_zone(browser_timezone)
        picked = Time.find_zone(browser_timezone).local(local.year, local.month, local.day, 16, local.min)

        expect(datetime_field.value).to eq(picked.strftime("%b %-d, %Y, %-l:%M %p"))
        expect(find("input[name='demo_form[last_login_at]']", visible: false).value).to eq(
          picked.utc.strftime("%Y-%m-%dT%H:%M:00Z")
        )
        expect(calendar).to be_visible
      end

      it "shows the field's datetime_format, with a 24-hour clock for H" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("last_login_at")
        # Same markup as `form_field :last_login_at, datetime_format: "%d/%m/%Y %H:%M"`; reconnect to pick it up.
        page.execute_script(<<~JS)
          const wrapper = document.getElementById("demo_form_last_login_at").closest(".datepicker-wrapper");
          const controller = window.Stimulus.getControllerForElementAndIdentifier(wrapper, "datepicker");
          controller.teardown();
          document.getElementById("demo_form_last_login_at").dataset.datetimeFormat = "%d/%m/%Y %H:%M";
          controller.connect();
        JS
        expect(page).to have_field("demo_form_last_login_at",
          with: demo_form.last_login_at.in_time_zone(browser_timezone).strftime("%d/%m/%Y %H:%M"))

        find("#demo_form_last_login_at").click
        calendar = find("[data-vc='calendar'] [data-vc='time']").ancestor("[data-vc='calendar']")
        expect(calendar.find("[data-vc-time-input='hour'] input").value).to eq(
          demo_form.last_login_at.in_time_zone(browser_timezone).strftime("%H")
        )
        expect(calendar).to have_no_css("[data-vc-time='keeping']")
      end
    end
  end

  describe "Text Area Input Fields" do
    context "Text input type" do
      it "displays textarea with correct value" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        # Description field has display_if condition - need active form
        expect(demo_form.is_active).to be true

        navigate_to_progressive_field("description")

        description_field = find("textarea[name='demo_form[description]']", visible: false)
        expect(description_field).to be_present
        expect(description_field.value).to eq("Test description")
      end

      it "accepts and saves textarea input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("description")

        fill_in "demo_form[description]", with: "Updated long description text", fill_options: {clear: :backspace}
        complete_progressive_form

        eventually { expect(demo_form.reload.description).to eq("Updated long description text") }
      end
    end
  end

  describe "Rich Content Input Fields" do
    context "Rich text input type" do
      it "displays rich text editor" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("content")

        # Rich text editor uses trix-editor
        rich_text_editor = find("lexxy-editor[input=\"demo_form_content_trix_input_demo_form_#{demo_form.id}\"]", visible: false)
        expect(rich_text_editor).to be_present
      end

      it "accepts and saves rich text content" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"
        # Fill in the hidden input that trix uses
        navigate_to_progressive_field("content")

        editor = find("lexxy-editor .lexxy-editor__content[contenteditable='true']", visible: false)
        editor.click
        editor.set("Rich formatted content")
        complete_progressive_form

        eventually { expect(demo_form.reload.content.body).to eq(ActionText::Content.new("<p>Rich formatted content</p>")) }
      end
    end
  end

  describe "File Upload Input Fields" do
    context "Single file upload input type" do
      it "displays single file upload field" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("image")

        file_field = find("input[name='demo_form[image]'][type='file']", visible: false)
        expect(file_field).to be_present
        expect(file_field[:multiple]).to eq("false")
      end

      it "enables Active Storage direct upload" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("image")

        file_field = find("input[name='demo_form[image]'][type='file']", visible: false)
        expect(file_field[:"data-direct-upload-url"]).to end_with("/rails/active_storage/direct_uploads")
      end
    end

    context "Multi file upload input type" do
      it "displays multiple file upload field" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("documents")

        files_field = find("input[name='demo_form[documents][]'][type='file']", visible: false)
        expect(files_field).to be_present
        expect(files_field[:multiple]).to eq("true")
      end

      it "enables Active Storage direct upload" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("documents")

        files_field = find("input[name='demo_form[documents][]'][type='file']", visible: false)
        expect(files_field[:"data-direct-upload-url"]).to end_with("/rails/active_storage/direct_uploads")
      end
    end

    context "Nested file upload input type" do
      let!(:constant_map) { FactoryBot.create(:constant_map, mappable: demo_form, constant: tag2) }

      it "enables Active Storage direct upload" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("constant_maps_attributes")

        nested_file_field = find("input[type='file'][name*='constant_maps_attributes']", visible: false)
        expect(nested_file_field[:"data-direct-upload-url"]).to end_with("/rails/active_storage/direct_uploads")
      end
    end
  end

  describe "Additional Input Types" do
    context "Phone input type" do
      it "displays phone input field" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("phone")

        phone_field = find("input[name='demo_form[phone]']", visible: false)
        expect(phone_field).to be_present
      end

      it "accepts and saves phone input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("phone")

        fill_in "demo_form[phone]", with: "+1 800 555 1234", fill_options: {clear: :backspace}
        complete_progressive_form
        eventually { expect(demo_form.reload.phone).to eq("+118005551234") }
      end
    end

    context "Email input type" do
      it "displays email input field with type=email" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("email")

        email_field = find("input[name='demo_form[email]']")
        expect(email_field).to be_present
        expect(email_field[:type]).to eq("email")
      end

      it "accepts and saves email input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("email")

        fill_in "demo_form[email]", with: "updated@example.com", fill_options: {clear: :backspace}
        complete_progressive_form

        eventually { expect(demo_form.reload.email).to eq("updated@example.com") }
      end
    end

    context "Color picker input type" do
      it "displays color picker input field with type=color" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("theme_color")

        color_field = find("input[name='demo_form[theme_color]']", visible: false)
        expect(color_field).to be_present
        expect(color_field[:type]).to eq("color")
      end

      it "accepts and saves color picker input" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("theme_color")

        page.execute_script("document.querySelector('input[name=\"demo_form[theme_color]\"]').value = '#ff5733'")
        complete_progressive_form

        eventually { expect(demo_form.reload.theme_color).to eq("#ff5733") }
      end
    end
  end

  describe "form_field parameter: placeholder" do
    it "renders configured placeholder on string field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(first("input[name='demo_form[name]']")[:placeholder]).to eq("Enter form name")
    end

    it "renders configured placeholder on integer field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(find("input[name='demo_form[age]']")[:placeholder]).to eq("Enter age")
    end

    it "renders configured placeholder on single select field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      currency_select = find("select[name='demo_form[currency_id]']")
      expect(currency_select).to have_css("option", text: "Select currency")
    end

    it "renders configured placeholder on email field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_field("email")

      expect(find("input[name='demo_form[email]']")[:placeholder]).to eq("user@example.com")
    end

    it "renders configured placeholder on phone field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_field("phone")

      expect(find("input[name='demo_form[phone]']", visible: false)[:placeholder]).to eq("+1 234 567 8900")
    end
  end

  describe "form_field parameter: helper_text" do
    it "renders helper text for string field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(page).to have_content("The name should be unique")
    end

    it "renders helper text for integer field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(page).to have_content("Must be a positive number")
    end

    it "renders helper text for email field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_field("email")

      expect(page).to have_content("Enter a valid email address")
    end

    it "renders helper text for color picker field" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_field("theme_color")

      expect(page).to have_content("Pick a theme color")
    end
  end

  describe "form_field parameter: is_required" do
    it "marks name field as required via data-cm-required attribute" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(first("input[name='demo_form[name]']")[:"data-cm-required"]).to eq("true")
    end

    it "marks age field as required via data-cm-required attribute" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(find("input[name='demo_form[age]']")[:"data-cm-required"]).to eq("true")
    end

    it "does not mark price field as required" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      expect(find("input[name='demo_form[price]']")[:"data-cm-required"]).not_to eq("true")
    end
  end

  describe "form_field parameter: display_if" do
    context "when condition evaluates to true" do
      it "renders the field" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        expect(demo_form.is_active).to be true
        navigate_to_progressive_field("description")

        expect(page).to have_css("textarea[name='demo_form[description]']", visible: false)
      end
    end

    context "when condition evaluates to false" do
      it "hides the field" do
        demo_form.update!(is_active: false)
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_step(3)

        expect(page).not_to have_css("textarea[name='demo_form[description]']", visible: true)
      end
    end
  end

  describe "form_field parameter: default_value" do
    it "pre-populates a switch field with default_value: true on the new form" do
      visit "/cm_admin/demo_forms/new"
      within "#new_demo_form" do
        fill_in "demo_form_name", with: "Test Form"
        fill_in "demo_form_age", with: 10
      end
      navigate_to_progressive_field("is_active")

      is_active_field = find("input[name='demo_form[is_active]'][type='checkbox']", visible: false)
      expect(is_active_field).to be_checked
    end

    it "pre-populates a single_select field with a string default_value on the new form" do
      visit "/cm_admin/demo_forms/new"

      fill_progressive_step0_required
      navigate_to_progressive_field("status")

      status_select = first("select[name='demo_form[status]']")
      expect(status_select.value).to eq("draft")
    end
  end

  describe "form_field parameter: label" do
    it "renders the default titleized field name as the label" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_field("is_active")

      expect(page).to have_content("Is Active")
    end

    it "renders a custom label when label option is set" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_step(7)

      expect(page).to have_content("Status (via collection)")
    end
  end

  describe "form_field parameter: collection" do
    it "renders select options from a static collection array" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_step(7)

      collection_selects = page.all("select[name='demo_form[status]']")
      collection_select = collection_selects.last
      option_values = collection_select.all("option").map(&:value)
      expect(option_values).to include("draft", "published", "rejected", "archived")
    end

    it "renders radio button group options from a static collection array" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_step(7)

      all_preference_radios = page.all("input[name='demo_form[preference]'][type='radio']")
      radio_values = all_preference_radios.map(&:value)
      expect(radio_values).to include("option_a", "option_b")
    end
  end

  describe "form_field parameter: disabled" do
    context "when disabled condition evaluates to false" do
      it "renders the field as enabled" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        expect(demo_form.is_featured).to be false
        navigate_to_progressive_step(7)

        name_inputs = page.all("input[data-custom-attr='test-value']", visible: false)
        expect(name_inputs.find { |i| i[:disabled] != "true" }).to be_present
      end
    end

    context "when disabled condition evaluates to true" do
      it "renders the field as disabled" do
        demo_form.update!(is_featured: true)
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_step(7)

        name_inputs = page.all("input[data-custom-attr='test-value']", visible: false)
        expect(name_inputs.find { |i| i[:disabled] == "true" }).to be_present
      end
    end
  end

  describe "form_field parameter: html_attrs" do
    it "renders custom data attributes on the input element" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_step(7)

      expect(page).to have_css("input[data-custom-attr='test-value']", visible: false)
    end
  end

  describe "form_field parameter: col_size" do
    it "wraps the field in a col-N div matching the configured col_size" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_step(7)

      input = find("input[data-custom-attr='test-value']", visible: false)
      expect(input.ancestor(".col-6", visible: false)).to be_present
    end
  end

  describe "form_field parameter: header_html_attrs" do
    it "renders radio button group labels with the specified CSS classes" do
      visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

      navigate_to_progressive_step(7)

      preference_labels = page.all("label.btn.btn-outline-primary.btn-sm", visible: false)
      expect(preference_labels).not_to be_empty
    end
  end

  describe "form_field parameter: image_preview" do
    context "when an image is already attached" do
      let!(:demo_form_with_image) do
        FactoryBot.create(:demo_form, :with_image,
          name: "Image Form",
          age: 25,
          user: other_user,
          currency:)
      end

      it "renders an img thumbnail inside the upload wrapper" do
        visit "/cm_admin/demo_forms/#{demo_form_with_image.id}/edit"

        navigate_to_progressive_field("image")

        within("[data-controller='single-file-upload']") do
          expect(page).to have_css("img", visible: false)
        end
      end
    end

    context "when no image is attached" do
      it "renders the upload label without a thumbnail" do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        navigate_to_progressive_field("image")

        within("[data-controller='single-file-upload']") do
          expect(page).not_to have_css("img", visible: true)
          expect(page).to have_css("label.cm-file-upload-label", visible: false)
        end
      end
    end
  end
end
