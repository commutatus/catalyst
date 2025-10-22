# spec/system/demo_forms_spec.rb
require 'rails_helper'

RSpec.describe 'DemoForms', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  let(:currency) { ::Constant.currency.sample }
  let(:tags) { ::Constant.tag.sample(2) }
  let(:categories) { ::Constant.category.sample(3) }

  it 'fills and submits the demo form' do
    visit '/cm_admin/demo_forms/new'

    expect(page).to have_selector('#new_demo_form')

    within '#new_demo_form' do
      fill_in 'demo_form_name', with: 'John Doe'
      fill_in 'demo_form_age', with: 30
      fill_in 'demo_form_price', with: 100.50

      select currency.name, from: 'demo_form_currency_id'

      tags.each do |value|
        select value.name, from: 'demo_form_tag_ids'
      end

      categories.each do |value|
        find("input[type='checkbox'][value='#{value.id}']").set(true)
      end

      set_flatpickr_date('demo_form_birth_date', '01-01-1990')
      set_flatpickr_date('demo_form_last_login_at', '01-05-2023 12:45')

      fill_in 'demo_form_description', with: 'A test description'

      check 'demo_form_is_active'
      check 'demo_form_is_featured'

      find("label[for='user_id_#{user.id}']").click

      # find("trix-editor[id='demo_form_content']", visible: false).click.set("Your rich text content here")

      attach_file 'demo_form_image', Rails.root.join('spec/support/fixtures/Image1.jpg')
      attach_file 'demo_form_documents', [
        Rails.root.join('spec/support/fixtures/download.txt'),
        Rails.root.join('spec/support/fixtures/sample.pdf')
      ]

      fill_in 'demo_form_form_url', with: 'https://example.com'

      choose('demo_form_preference_option_1')
    end

    click_button 'Save'

    expect(page).to have_content('John Doe')
    expect(page).to have_content('30')
    expect(page).to have_content('100.5')
    expect(page).to have_content(currency.name)
    expect(page).to have_content('01-01-1990')
    expect(page).to have_css('time[datetime="2023-05-01T12:45:00Z"]')
    expect(page).to have_content('A test description')

    # pending: for some reason, this field is not set when running the whole of rspec
    # it's set when running the test in isolation
    # expect(page).to have_content('Your rich text content here')

    expect(page).to have_content(user.full_name)
    expect(page).to have_content('View Form')
    expect(page).to have_content("Is Active\ntrue")
    expect(page).to have_content("Is Featured\ntrue")
    expect(page).to have_content("download.txt\nsample.pdf")
    expect(page).to have_content(tags.sort_by(&:id).map(&:name).join(', '))
    expect(page).to have_content(categories.sort_by(&:id).map(&:name).join(', '))
    expect(page).to have_content('option_1')

    expect(DemoForm.last.name).to eq('John Doe')
  end
end
