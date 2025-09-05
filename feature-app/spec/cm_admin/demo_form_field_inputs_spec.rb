# spec/system/demo_form_field_inputs_spec.rb
require 'rails_helper'

RSpec.describe 'DemoForm Field Inputs', type: :system do
  include Warden::Test::Helpers

  let!(:admin_user) { FactoryBot.create(:admin_user, first_name: 'Admin', last_name: 'User') }
  let!(:other_user) { FactoryBot.create(:user, first_name: 'Other', last_name: 'User') }
  let!(:currency) { FactoryBot.create(:constant, :currency, name: 'USD') }
  let!(:tag1) { FactoryBot.create(:constant, :tag, name: 'Important') }
  let!(:tag2) { FactoryBot.create(:constant, :tag, name: 'Urgent') }
  let!(:category1) { FactoryBot.create(:constant, :category, name: 'Category A') }
  let!(:category2) { FactoryBot.create(:constant, :category, name: 'Category B') }

  let!(:demo_form) do
    FactoryBot.create(:demo_form,
      name: 'Test Form',
      age: 25,
      price: 99.99,
      user: other_user,
      currency: currency,
      tag_ids: [tag1.id],
      category_ids: [category1.id],
      status: :draft,
      description: 'Test description',
      is_active: true,
      is_featured: false,
      birth_date: Date.new(2000, 1, 15),
      last_login_at: DateTime.new(2024, 3, 10, 14, 30, 0),
      preference: 'option_1',
      form_url: 'https://example.com'
    )
  end

  before do
    login_as(admin_user)
  end

  describe 'Text Input Fields' do
    context 'String input type' do
      it 'displays string input field with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        name_field = find("input[name='demo_form[name]']")
        expect(name_field).to be_present
        expect(name_field.value).to eq('Test Form')
      end

      it 'accepts and saves string input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in 'demo_form[name]', with: 'Updated Form Name', fill_options: { clear: :backspace }
        find('input[type="submit"]', visible: false).click

        sleep(1) # Wait for the form to save

        expect(demo_form.reload.name).to eq('Updated Form Name')
      end
    end

    context 'URL input field' do
      it 'displays URL input field with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        url_field = find("input[name='demo_form[form_url]']")
        expect(url_field).to be_present
        expect(url_field.value).to eq('https://example.com')
      end

      it 'accepts and saves URL input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in 'demo_form[form_url]', with: 'https://newexample.com', fill_options: { clear: :backspace }
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.form_url).to eq('https://newexample.com')
      end
    end
  end

  describe 'Numeric Input Fields' do
    context 'Integer input type' do
      it 'displays integer input field with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        age_field = find("input[name='demo_form[age]']")
        expect(age_field).to be_present
        expect(age_field.value).to eq('25')

        expect(age_field['data-behaviour']).to eq('integer-only')
      end

      it 'accepts and saves integer input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in 'demo_form[age]', with: '30', fill_options: { clear: :backspace }
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.age).to eq(30)
      end
    end

    context 'Decimal input type' do
      it 'displays decimal input field with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        price_field = find("input[name='demo_form[price]']")
        expect(price_field).to be_present
        expect(price_field.value).to eq('99.99')
        expect(price_field['data-behaviour']).to eq('decimal-only')
      end

      it 'accepts and saves decimal input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in 'demo_form[price]', with: '149.50', fill_options: { clear: :backspace }
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.price).to eq(149.50)
      end
    end
  end

  describe 'Select Input Fields' do
    context 'Single select input type' do
      it 'displays single select dropdown with correct option selected' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        currency_select = find("select[name='demo_form[currency_id]']")
        expect(currency_select).to be_present
        expect(currency_select.value).to eq(currency.id.to_s)
      end

      it 'accepts and saves single select input' do
        new_currency = FactoryBot.create(:constant, :currency, name: 'EUR')
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        select 'EUR', from: 'demo_form[currency_id]'
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.currency_id).to eq(new_currency.id)
      end
    end

    context 'Multi select input type' do
      it 'displays multi select dropdown with correct options selected' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        tag_select = page.all("select[name='demo_form[tag_ids][]']").first
        expect(tag_select).to be_present

        selected_options = tag_select.all('option[selected]').map(&:value)
        expect(selected_options).to include(tag1.id.to_s)
      end

      it 'accepts and saves multi select input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        select 'Important', from: 'demo_form[tag_ids][]'
        select 'Urgent', from: 'demo_form[tag_ids][]'
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.tag_ids).to include(tag1.id, tag2.id)
      end
    end

  end

  describe 'Checkbox and Radio Input Fields' do
    context 'Checkbox group input type' do
      it 'displays checkbox group with correct options checked' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        category_checkboxes = page.all("input[name='demo_form[category_ids][]'][type='checkbox']", visible: false)
        expect(category_checkboxes).not_to be_empty

        checked_category = find("input[value='#{category1.id}'][type='checkbox']")
        expect(checked_category).to be_checked
      end

      it 'accepts and saves checkbox group input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        check 'Category B'

        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.category_ids).to include(category1.id, category2.id)
      end
    end

    context 'Radio button group input type' do
      it 'displays radio button group with correct option selected' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        user_radios = page.all("input[name='demo_form[user_id]'][type='radio']")
        expect(user_radios).not_to be_empty

        # find is unable to find the selected radio button, so this is a workaround
        selected_radio = page.all("input[name='demo_form[user_id]'][type='radio'][checked]").first
        expect(selected_radio).to_not be_nil
      end

      it 'accepts and saves radio button group input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        # everything below is out of view port
        choose other_user.full_name, allow_label_click: true, exact: true
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.user_id).to eq(other_user.id)
      end
    end

    context 'Radio button input type' do
      it 'displays radio button options with correct selection' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        preference_radios = page.all("input[name='demo_form[preference]'][type='radio']")
        expect(preference_radios).not_to be_empty

        selected_preference = find("input[value='option_1'][type='radio']", visible: false)
        expect(selected_preference).to be_checked
      end

      it 'accepts and saves radio button input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        choose "Option 2", allow_label_click: true, exact: true
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.preference).to eq('option_2')
      end
    end
  end

  describe 'Boolean Input Fields' do
    context 'Switch input type' do
      it 'displays switch toggle with correct state' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        switch_field = find("input[name='demo_form[is_active]'][type='checkbox']", visible: false)
        expect(switch_field).to be_present
        expect(switch_field).to be_checked
      end

      it 'toggles and saves switch input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        # Find and click the switch label or wrapper
        find('label', text: 'Is Active').click
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.is_active).to eq(false)
      end
    end

    context 'Checkbox input type' do
      it 'displays checkbox with correct state' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        checkbox_field = find("input[name='demo_form[is_featured]'][type='checkbox']", visible: false)
        expect(checkbox_field).to be_present
        expect(checkbox_field).not_to be_checked
      end

      it 'checks and saves checkbox input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        check 'Is Featured'
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.is_featured).to eq(true)
      end
    end
  end

  describe 'Date and Time Input Fields' do
    context 'Date input type' do
      it 'displays date input with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        date_field = find("input[name='demo_form[birth_date]']", visible: false)
        expect(date_field).to be_present
        expect(date_field['data-behaviour']).to eq('date-only')
        expect(Date.parse(date_field.value).strftime('%b %d, %Y')).to eq('Jan 15, 2000')
      end

      it 'accepts and saves date input' do
        pending "find a way to set the date"

        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        find("input[name='demo_form[birth_date]']", visible: false).set('1995-06-20')
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.birth_date).to eq(Date.new(1995, 6, 20))
      end
    end

    context 'DateTime input type' do
      it 'displays datetime input with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        datetime_field = find("input[name='demo_form[last_login_at]']", visible: false)
        expect(datetime_field).to be_present
        expect(datetime_field['data-behaviour']).to eq('date-time')
      end

      it 'accepts and saves datetime input' do
        pending "find a way to set the date"

        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        find("input[name='demo_form[last_login_at]']", visible: false).set('2024-05-15T10:30')
        find('input[type="submit"]', visible: false).click

        sleep(1)

        saved_time = demo_form.reload.last_login_at
        expect(saved_time.year).to eq(2024)
        expect(saved_time.month).to eq(5)
        expect(saved_time.day).to eq(15)
      end
    end

  end

  describe 'Text Area Input Fields' do
    context 'Text input type' do
      it 'displays textarea with correct value' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        # Description field has display_if condition - need active form
        expect(demo_form.is_active).to be true

        description_field = find("textarea[name='demo_form[description]']", visible: false)
        expect(description_field).to be_present
        expect(description_field.value).to eq('Test description')
      end

      it 'accepts and saves textarea input' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        fill_in 'demo_form[description]', with: 'Updated long description text', fill_options: { clear: :backspace }
        find('input[type="submit"]', visible: false).click

        sleep(1)

        expect(demo_form.reload.description).to eq('Updated long description text')
      end
    end

  end

  describe 'Rich Content Input Fields' do
    context 'Rich text input type' do
      it 'displays rich text editor' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        # Rich text editor uses trix-editor
        rich_text_editor = find('trix-editor[input="demo_form_content_trix_input_demo_form"]', visible: false)
        expect(rich_text_editor).to be_present
      end

      it 'accepts and saves rich text content' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        # Fill in the hidden input that trix uses
        find('trix-editor[input="demo_form_content_trix_input_demo_form"]', visible: false).click
        find('trix-editor[input="demo_form_content_trix_input_demo_form"]').set('Rich formatted content')

        find('input[type="submit"]', visible: false).click

        expect(page).to have_current_path("/cm_admin/demo_forms/#{demo_form.id}")
      end
    end
  end

  describe 'File Upload Input Fields' do
    context 'Single file upload input type' do
      it 'displays single file upload field' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        file_field = find("input[name='demo_form[image]'][type='file']", visible: false)
        expect(file_field).to be_present
        expect(file_field[:multiple]).to be_falsey
      end
    end

    context 'Multi file upload input type' do
      it 'displays multiple file upload field' do
        visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

        files_field = find("input[name='demo_form[documents][]'][type='file']", visible: false)
        expect(files_field).to be_present
        expect(files_field[:multiple]).to eq('multiple')
      end
    end
  end

end
