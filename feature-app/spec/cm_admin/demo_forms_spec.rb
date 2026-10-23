# spec/system/demo_forms_spec.rb
require 'rails_helper'

RSpec.describe 'DemoForms', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  let!(:currency) { FactoryBot.create(:constant, :currency, name: 'USD') }
  let!(:tag1) { FactoryBot.create(:constant, :tag, name: 'Important') }
  let!(:tag2) { FactoryBot.create(:constant, :tag, name: 'Urgent') }
  let!(:category1) { FactoryBot.create(:constant, :category, name: 'Category A') }
  let!(:category2) { FactoryBot.create(:constant, :category, name: 'Category B') }
  let!(:category3) { FactoryBot.create(:constant, :category, name: 'Category C') }

  let(:tags) { [tag1, tag2] }
  let(:categories) { [category1, category2, category3] }

  it 'fills and submits the demo form' do
    visit '/cm_admin/demo_forms/new'

    expect(page).to have_selector('#new_demo_form')

    within '#new_demo_form' do
      fill_in 'demo_form_name', with: 'John Doe'
      fill_in 'demo_form_age', with: 30
      fill_in 'demo_form_price', with: 100.50

      select currency.name, from: 'demo_form_currency_id'
    end
    click_progressive_next

    within '#new_demo_form' do
      tags.each do |tag|
        select tag.name, from: 'demo_form_tag_ids'
      end

      categories.each do |category|
        find("input[type='checkbox'][value='#{category.id}']").set(true)
      end
    end
    click_progressive_next

    within '#new_demo_form' do
      set_flatpickr_date('demo_form_birth_date', '01-01-1990')
      set_flatpickr_date('demo_form_last_login_at', '01-05-2023 12:45')
    end
    click_progressive_next

    # Skip Content (step 3 - description is gated by display_if is_active) and
    # Media (step 4 - file uploads on intermediate steps cannot be persisted in
    # the session draft; UploadedFile does not survive the round trip)
    click_progressive_next
    click_progressive_next

    within '#new_demo_form' do
      check 'demo_form_is_active'
      check 'demo_form_is_featured'

      choose user.full_name, allow_label_click: true
      choose('demo_form_preference_option_1')
    end
    click_progressive_next

    within '#new_demo_form' do
      fill_in 'demo_form_form_url', with: 'https://example.com'
    end

    complete_progressive_form

    expect(page).to have_content('John Doe')
    expect(page).to have_content('30')
    expect(page).to have_content('100.5')
    expect(page).to have_content(currency.name)
    expect(page).to have_content('01-01-1990')
    expect(page).to have_css('time[datetime="2023-05-01T12:45:00Z"]')

    expect(page).to have_content(user.full_name)
    expect(page).to have_content('View Form')
    expect(page).to have_content("Is Active\nYes")
    expect(page).to have_content("Is Featured\nYes")
    expect(page).to have_content(tags.map(&:name).join(', '))
    expect(page).to have_content(categories.map(&:name).join(', '))
    expect(page).to have_content('option_1')

    expect(DemoForm.last.name).to eq('John Doe')
  end

  it 'discards the wizard and purges the draft' do
    visit '/cm_admin/demo_forms'
    visit '/cm_admin/demo_forms/new'

    within '#new_demo_form' do
      fill_in 'demo_form_name', with: 'John Doe'
      fill_in 'demo_form_age', with: 30
    end

    click_button 'Discard'
    page.driver.browser.switch_to.alert.accept if page.driver.browser.switch_to.alert.present?

    expect(page).to have_current_path('/cm_admin/demo_forms')
    expect(CtFormDraft.for_owner(user).count).to eq(0)
  end

  describe 'form validation' do
    it 'shows validation error when required fields are missing' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      click_progressive_next

      begin
        expect(page).to have_css('.is-invalid')
      rescue StandardError
        expect(page).to have_content("Name can't be blank")
      end
    end

    it 'shows validation error when age is missing' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        select currency.name, from: 'demo_form_currency_id'
      end

      click_progressive_next

      begin
        expect(page).to have_css('.is-invalid')
      rescue StandardError
        expect(page).to have_content("Age can't be blank")
      end
    end

    it 'shows validation error for invalid URL format' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('form_url')

      within '#new_demo_form' do
        fill_in 'demo_form_form_url', with: 'invalid-url'
      end

      click_progressive_next

      begin
        expect(page).to have_css('.is-invalid')
      rescue StandardError
        expect(page).to have_content('Form url must be a valid URL')
      end
    end

    it 'allows blank URL field' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('user_id')
      choose user.full_name, allow_label_click: true

      navigate_to_progressive_field('form_url')

      within '#new_demo_form' do
        fill_in 'demo_form_form_url', with: ''
      end

      complete_progressive_form

      expect(page).to have_content('Test Form')
      expect(DemoForm.last.form_url).to be_empty
    end
  end

  describe 'form field parameters' do
    it 'displays helper method options for single select' do
      visit '/cm_admin/demo_forms/new'

      currency_select = find('select[name="demo_form[currency_id]"]')
      options = currency_select.all('option').map(&:text)

      expect(options).not_to be_empty
      expect(options).to include(currency.name)
    end

    it 'displays helper method options for multi select' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('tag_ids')

      tag_select = find('select[name="demo_form[tag_ids][]"]')
      options = tag_select.all('option').map(&:text)

      expect(options).not_to be_empty
      expect(options).to include(tag1.name, tag2.name)
    end

    it 'displays helper method options for checkbox group' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('category_ids')

      category_checkboxes = all('input[name="demo_form[category_ids][]"][type="checkbox"]')
      expect(category_checkboxes).not_to be_empty
    end

    it 'displays helper method options for radio button group' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('user_id')

      user_radios = page.all('input[name="demo_form[user_id]"][type="radio"]')
      expect(user_radios).not_to be_empty
    end

    it 'displays helper method options for radio button' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('preference')

      preference_radios = all('input[name="demo_form[preference]"][type="radio"]')
      expect(preference_radios).not_to be_empty
    end

    it 'displays status select with helper method options' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('status')

      status_select = find('select[name="demo_form[status]"]')
      options = status_select.all('option').map(&:text)

      expect(options).to include('Draft', 'Published', 'Rejected', 'Archived')
    end
  end

  describe 'form field behaviors' do
    it 'displays date picker with correct behaviour attribute' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('birth_date')

      date_field = find('input[name="demo_form[birth_date]"]', visible: false)
      expect(date_field['data-behaviour']).to eq('date-only')
    end

    it 'displays datetime picker with correct behaviour attribute' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('last_login_at')

      datetime_field = find('input[name="demo_form[last_login_at]"]', visible: false)
      expect(datetime_field['data-behaviour']).to eq('date-time')
    end

    it 'displays integer field with correct behaviour attribute' do
      visit '/cm_admin/demo_forms/new'

      integer_field = find('input[name="demo_form[age]"]')
      expect(integer_field['data-behaviour']).to eq('integer-only')
    end

    it 'displays decimal field with correct behaviour attribute' do
      visit '/cm_admin/demo_forms/new'

      decimal_field = find('input[name="demo_form[price]"]')
      expect(decimal_field['data-behaviour']).to eq('decimal-only')
    end

    it 'displays switch field as checkbox' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('is_active')

      switch_field = find('input[name="demo_form[is_active]"][type="checkbox"]', visible: false)
      expect(switch_field).to be_present
    end

    it 'displays checkbox field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('is_featured')

      checkbox_field = find('input[name="demo_form[is_featured]"][type="checkbox"]', visible: false)
      expect(checkbox_field).to be_present
    end
  end

  describe 'form submission' do
    it 'navigates to show page after successful creation' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('user_id')
      choose user.full_name, allow_label_click: true

      complete_progressive_form

      expect(page).to have_current_path(%r{/cm_admin/demo_forms/\d+})
      expect(page).to have_content('Test Form')
    end

    it 'stays on form page after validation error' do
      visit '/cm_admin/demo_forms/new'

      click_progressive_next

      expect(page).to have_current_path('/cm_admin/demo_forms/new')
      begin
        expect(page).to have_css('.is-invalid')
      rescue StandardError
        expect(page).to have_content("Name can't be blank")
      end
    end
  end

  describe 'new field types' do
    it 'displays email input field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('email')

      email_field = find('input[name="demo_form[email]"]')
      expect(email_field).to be_present
      expect(email_field[:type]).to eq('email')
    end

    it 'accepts and saves valid email' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('user_id')
      choose user.full_name, allow_label_click: true

      navigate_to_progressive_field('email')

      within '#new_demo_form' do
        fill_in 'demo_form_email', with: 'test@example.com'
      end

      complete_progressive_form

      expect(DemoForm.last.email).to eq('test@example.com')
    end

    it 'shows validation error for invalid email' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('email')

      within '#new_demo_form' do
        fill_in 'demo_form_email', with: 'invalid-email'
      end

      # type=email inputs are blocked by native browser validation, so submit
      # via JS to exercise the server-side validation path
      page.execute_script("document.querySelector('#new_demo_form').submit()")

      begin
        expect(page).to have_css('.is-invalid')
      rescue StandardError
        expect(page).to have_content('Email is invalid')
      end
    end

    it 'displays phone input field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('phone')

      phone_field = find('input[name="demo_form[phone]"]')
      expect(phone_field).to be_present
      expect(phone_field[:type]).to eq('tel')
    end

    it 'accepts and saves phone number' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('user_id')
      choose user.full_name, allow_label_click: true

      navigate_to_progressive_field('phone')

      within '#new_demo_form' do
        fill_in 'demo_form_phone', with: '+1 234 567 8900'
      end

      complete_progressive_form

      # intl-tel-input normalizes the value as it is typed
      expect(DemoForm.last.phone).to eq('+1 234-567-8900')
    end

    it 'displays color picker input field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('theme_color')

      color_field = find('input[name="demo_form[theme_color]"]')
      expect(color_field).to be_present
      expect(color_field[:type]).to eq('color')
    end

    it 'accepts and saves color value' do
      visit '/cm_admin/demo_forms/new'

      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 30
        select currency.name, from: 'demo_form_currency_id'
      end

      navigate_to_progressive_field('user_id')
      choose user.full_name, allow_label_click: true

      navigate_to_progressive_field('theme_color')

      within '#new_demo_form' do
        find('input[name="demo_form[theme_color]"]').set('#ff5733')
      end

      complete_progressive_form

      expect(DemoForm.last.theme_color).to eq('#ff5733')
    end
  end

  describe 'form field parameters' do
    it 'displays placeholder text on string field' do
      visit '/cm_admin/demo_forms/new'

      name_field = find('input[name="demo_form[name]"]')
      expect(name_field[:placeholder]).to eq('Enter form name')
    end

    it 'displays placeholder text on integer field' do
      visit '/cm_admin/demo_forms/new'

      age_field = find('input[name="demo_form[age]"]')
      expect(age_field[:placeholder]).to eq('Enter age')
    end

    it 'displays placeholder text on decimal field' do
      visit '/cm_admin/demo_forms/new'

      price_field = find('input[name="demo_form[price]"]')
      expect(price_field[:placeholder]).to eq('Enter price')
    end

    it 'displays placeholder text on date field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('birth_date')

      date_field = find('input[name="demo_form[birth_date]"]', visible: false)
      expect(date_field[:placeholder]).to eq('Select birth date')
    end

    it 'displays placeholder text on datetime field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('last_login_at')

      datetime_field = find('input[name="demo_form[last_login_at]"]', visible: false)
      expect(datetime_field[:placeholder]).to eq('Select date and time')
    end

    it 'displays placeholder text on email field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('email')

      email_field = find('input[name="demo_form[email]"]')
      expect(email_field[:placeholder]).to eq('user@example.com')
    end

    it 'displays placeholder text on phone field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('phone')

      phone_field = find('input[name="demo_form[phone]"]')
      expect(phone_field[:placeholder]).to eq('+1 234 567 8900')
    end

    it 'displays placeholder text on color field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('theme_color')

      color_field = find('input[name="demo_form[theme_color]"]')
      expect(color_field[:placeholder]).to eq('#000000')
    end

    it 'displays helper text for name field' do
      visit '/cm_admin/demo_forms/new'

      expect(page).to have_content('The name should be unique')
    end

    it 'displays helper text for age field' do
      visit '/cm_admin/demo_forms/new'

      expect(page).to have_content('Must be a positive number')
    end

    it 'displays helper text for price field' do
      visit '/cm_admin/demo_forms/new'

      expect(page).to have_content('Price in USD')
    end

    it 'displays helper text for email field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('email')

      expect(page).to have_content('Enter a valid email address')
    end

    it 'displays helper text for phone field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('phone')

      expect(page).to have_content('Include country code')
    end

    it 'displays helper text for color field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('theme_color')

      expect(page).to have_content('Pick a theme color')
    end

    it 'displays helper text for URL field' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('form_url')

      expect(page).to have_content('Must be a valid URL')
    end

    it 'sets default value for is_active switch' do
      visit '/cm_admin/demo_forms/new'

      # is_active default_value: ->(record) { record.age < 18 } - use an age under 18
      within '#new_demo_form' do
        fill_in 'demo_form_name', with: 'Test Form'
        fill_in 'demo_form_age', with: 10
      end
      navigate_to_progressive_field('is_active')

      switch_field = find('input[name="demo_form[is_active]"][type="checkbox"]', visible: false)
      expect(switch_field).to be_checked
    end

    it 'sets default value for is_featured checkbox to unchecked' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('is_featured')

      checkbox_field = find('input[name="demo_form[is_featured]"][type="checkbox"]', visible: false)
      expect(checkbox_field).not_to be_checked
    end

    it 'sets default value for status select' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('status')

      status_select = find('select[name="demo_form[status]"]')
      expect(status_select.value).to eq('draft')
    end

    it 'has image_preview enabled for image upload' do
      visit '/cm_admin/demo_forms/new'

      fill_progressive_step0_required
      navigate_to_progressive_field('image')

      image_field = find('input[name="demo_form[image]"][type="file"]', visible: false)
      expect(image_field).to be_present
    end
  end

  describe 'index page' do
    # Emails are pinned: the search filter also scans :email, and Faker can emit
    # ".test" domains that would match the "Test Form" term non-deterministically.
    let!(:demo_form1) { FactoryBot.create(:demo_form, name: 'Test Form One', email: 'one@mail.com', age: 25, currency: currency, user: user) }
    let!(:demo_form2) { FactoryBot.create(:demo_form, name: 'Test Form Two', email: 'two@mail.com', age: 30, currency: currency, user: user) }
    let!(:demo_form3) { FactoryBot.create(:demo_form, name: 'Another Form', email: 'other@mail.com', age: 35, currency: currency, user: user) }

    def fill_in_search_field(text)
      # Set the value in one shot - per-keystroke typing races with the Turbo
      # re-render that replaces the search input after each keyup.
      page.execute_script(<<~JS)
        const input = document.querySelector('input[data-filter-target="searchInput"]');
        const setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
        setter.call(input, #{text.inspect});
        input.dispatchEvent(new Event('input', { bubbles: true }));
        input.dispatchEvent(new KeyboardEvent('keyup', { bubbles: true }));
      JS
    end

    it 'displays search input with correct placeholder' do
      visit '/cm_admin/demo_forms'

      search_input = find('input[data-filter-target="searchInput"]')
      expect(search_input).to be_present
      expect(search_input[:placeholder]).to eq('Search')
    end

    it 'filters demo forms by name using search input' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('Test Form')

      expect(page).to have_no_content('Another Form', wait: 5)
      expect(page).to have_content('Test Form One')
      expect(page).to have_content('Test Form Two')
    end

    it 'shows all demo forms when search input is cleared' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('Test Form')
      expect(page).to have_no_content('Another Form', wait: 5)

      fill_in_search_field('')
      expect(page).to have_content('Another Form', wait: 5)
      expect(page).to have_content('Test Form One')
      expect(page).to have_content('Test Form Two')
    end

    it 'displays no results when search term does not match any demo form' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('NonExistent')

      expect(page).to have_no_content('Test Form One', wait: 5)
      expect(page).to have_no_content('Test Form Two')
      expect(page).to have_no_content('Another Form')
    end

    it 'filters demo forms case-insensitively' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('test form')

      expect(page).to have_no_content('Another Form', wait: 5)
      expect(page).to have_content('Test Form One')
      expect(page).to have_content('Test Form Two')
    end

    it 'filters demo forms with partial match' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('One')
      sleep(1)

      expect(page).to have_content('Test Form One')
      expect(page).not_to have_content('Test Form Two')
      expect(page).not_to have_content('Another Form')
    end
  end
end
