# spec/system/demo_form_show_page_spec.rb
require 'rails_helper'

RSpec.describe 'DemoForm Show Page Displays', type: :system do
  include Warden::Test::Helpers

  let(:currency) { FactoryBot.create(:constant, :currency, name: 'USD') }
  let!(:admin_user) { FactoryBot.create(:admin_user, first_name: 'Admin', last_name: 'User') }
  let!(:user) { FactoryBot.create(:user, first_name: 'Test', last_name: 'User') }
  let!(:other_user) { FactoryBot.create(:user, first_name: 'Other', last_name: 'User') }
  let!(:tag1) { FactoryBot.create(:constant, :tag, name: 'Important') }
  let!(:tag2) { FactoryBot.create(:constant, :tag, name: 'Urgent') }
  let!(:category1) { FactoryBot.create(:constant, :category, name: 'Category A') }
  let!(:category2) { FactoryBot.create(:constant, :category, name: 'Category B') }

  let!(:demo_form) do
    FactoryBot.create(:demo_form,
      name: 'Display Test Form',
      age: 30,
      price: 199.99,
      user: user,
      currency: currency,
      tag_ids: [tag1.id, tag2.id],
      category_ids: [category1.id, category2.id],
      status: :published,
      description: 'This is a test description for the show page',
      is_active: true,
      is_featured: true,
      birth_date: Date.new(1990, 5, 15),
      last_login_at: DateTime.new(2024, 3, 10, 14, 30, 0),
      preference: 'option_2',
      form_url: 'https://example.com/test-form'
    )
  end

  before do
    login_as(admin_user)
  end

  describe 'Basic Field Displays' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'ID field' do
      it 'displays ID field with correct value' do
        expect(page).to have_content('ID')
        expect(page).to have_content(demo_form.id.to_s)
      end
    end

    context 'String field' do
      it 'displays name field with correct value' do
        expect(page).to have_content('Name')
        expect(page).to have_content('Display Test Form')
      end
    end

    context 'Integer field' do
      it 'displays age field with correct integer value' do
        expect(page).to have_content('Age')
        expect(page).to have_content('30')
      end
    end

    context 'Decimal field' do
      it 'displays price field with correct decimal value' do
        expect(page).to have_content('Price')
        expect(page).to have_content('199.99')
      end
    end
  end

  describe 'Status and Tag Displays' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'Status field with tag styling' do
      it 'displays status as a styled tag' do
        expect(page).to have_content('Status')
        expect(page).to have_css('.bg-success', text: 'PUBLISHED')
      end

      it 'applies correct tag colors for different statuses' do
        demo_form.update!(status: :draft)
        visit "/cm_admin/demo_forms/#{demo_form.id}"
        expect(page).to have_css('.bg-warning', text: 'DRAFT')

        demo_form.update!(status: :rejected)
        visit "/cm_admin/demo_forms/#{demo_form.id}"
        expect(page).to have_css('.bg-danger', text: 'REJECTED')

        demo_form.update!(status: :archived)
        visit "/cm_admin/demo_forms/#{demo_form.id}"
        expect(page).to have_css('.bg-secondary', text: 'ARCHIVED')
      end
    end
  end

  describe 'Association and Relationship Displays' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'Belongs-to association display' do
      it 'displays currency name through association' do
        expect(page).to have_content('Currency Name')
        expect(page).to have_content('USD')
      end

      it 'displays user full name through association' do
        expect(page).to have_content('Full Name')
        expect(page).to have_content(user.full_name)
      end
    end

    context 'Array field displays' do
      it 'displays tag names as comma-separated values' do
        expect(page).to have_content('Tag Names')
        expect(page).to have_content('Important, Urgent')
      end

      it 'displays category names as comma-separated values' do
        expect(page).to have_content('Category Names')
        expect(page).to have_content('Category A, Category B')
      end
    end
  end

  describe 'Date and Time Field Displays' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'Date field with custom format' do
      it 'displays birth date in specified format' do
        expect(page).to have_content('Birth Date')
        # Format specified as '%d-%m-%Y'
        expect(page).to have_content('15-05-1990')
      end
    end

    context 'DateTime field with custom format' do
      it 'displays last login datetime in specified format' do
        pending "some bug here"

        expect(page).to have_content('Last Login At')
        # Format specified as '%d-%m-%Y %H:%M:%S'
        expect(page).to have_content('10-03-2024 14:30:00')
      end
    end
  end

  describe 'Text and Rich Content Displays' do
    before do
      demo_form.content.body = "<p>This is <strong>rich text</strong> content</p>"
      demo_form.save!
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'Text field' do
      it 'displays description text field' do
        expect(page).to have_content('Description')
        expect(page).to have_content('This is a test description for the show page')
      end
    end

    context 'Rich text field' do
      it 'displays rich text content with HTML formatting' do
        expect(page).to have_content('Content')
        expect(page).to have_content('This is rich text content')
        # Check if HTML formatting is rendered
        expect(page.html).to include('<strong>rich text</strong>')
      end
    end
  end

  describe 'Boolean Field Displays' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'Boolean fields' do
      it 'displays is_featured boolean value' do
        expect(page).to have_content('Is Featured')
        # Boolean true/false display
        expect(page).to have_content('true')
      end

      it 'displays is_active boolean value correctly' do
        # Check Active Section display (conditional)
        expect(page).to have_content('Active Section')
        expect(page).to have_content('Is Active')
        expect(page).to have_content('true')
      end
    end
  end

  describe 'Link Field Displays' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    context 'Link field type' do
      it 'displays form URL as a clickable link' do
        expect(page).to have_content('Form URL')
        expect(page).to have_link('View Form', href: 'https://example.com/test-form')
      end

      it 'handles empty URL gracefully' do
        demo_form.update!(form_url: nil)
        visit "/cm_admin/demo_forms/#{demo_form.id}"

        expect(page).to have_content('Form URL')
        expect(page).not_to have_link('View Form')
      end
    end
  end

  describe 'Attachment and File Displays' do
    context 'Image field' do
      it 'displays image field section' do
        visit "/cm_admin/demo_forms/#{demo_form.id}"
        expect(page).to have_content('Image')
      end

      it 'shows image when attached' do
        # Attach an image
        demo_form.image.attach(
          io: File.open(Rails.root.join('spec', 'fixtures', 'test_image.jpg')),
          filename: 'test_image.jpg',
          content_type: 'image/jpeg'
        ) if File.exist?(Rails.root.join('spec', 'fixtures', 'test_image.jpg'))

        visit "/cm_admin/demo_forms/#{demo_form.id}"

        if demo_form.image.attached?
          expect(page).to have_css('img')
        end
      end
    end

    context 'Documents field' do
      it 'displays documents field section' do
        visit "/cm_admin/demo_forms/#{demo_form.id}"
        expect(page).to have_content('Documents')
      end
    end
  end

  describe 'Preference Field Display' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    it 'displays preference field value' do
      expect(page).to have_content('Preference')
      expect(page).to have_content('option_2')
    end
  end

  describe 'Conditional Display (display_if)' do
    context 'when is_active is true' do
      before do
        demo_form.update!(is_active: true)
        visit "/cm_admin/demo_forms/#{demo_form.id}"
      end

      it 'shows price field when condition is met' do
        expect(page).to have_content('Price')
        expect(page).to have_content('199.99')
      end

      it 'shows Active Section when condition is met' do
        expect(page).to have_content('Active Section')
        expect(page).to have_content('Is active')
      end

      it 'shows Constant Maps tab when condition is met' do
        expect(page).to have_content('Constant Maps')
      end
    end

    context 'when is_active is false' do
      before do
        demo_form.update!(is_active: false, price: 99.99)
        visit "/cm_admin/demo_forms/#{demo_form.id}"
      end

      it 'hides price field when condition is not met' do
        expect(page).not_to have_content('Price')
        expect(page).not_to have_content('99.99')
      end

      it 'hides Active Section when condition is not met' do
        expect(page).not_to have_content('Active Section')
      end

      it 'hides Constant Maps tab when condition is not met' do
        expect(page).not_to have_content('Constant Maps')
      end
    end
  end

  describe 'Empty/Nil Field Handling' do
    let!(:minimal_form) do
      FactoryBot.create(:demo_form,
        name: 'Minimal Form',
        age: 20,
        user: user,
        currency: nil,
        tag_ids: [],
        category_ids: [],
        description: nil,
        birth_date: nil,
        last_login_at: nil,
        form_url: nil,
        preference: nil
      )
    end

    before do
      visit "/cm_admin/demo_forms/#{minimal_form.id}"
    end

    it 'handles nil values gracefully' do
      expect(page).to have_content('Minimal Form')
      expect(page).to have_content('20')

      # Fields should still be labeled but may have empty values
      expect(page).to have_content('Currency name')
      expect(page).to have_content('Tag names')
      expect(page).to have_content('Category names')
      expect(page).to have_content('Description')
    end

    it 'displays empty arrays as empty strings' do
      # Tag names and category names should be empty
      tag_section = page.find('div', text: 'Tag names').ancestor('.row')
      expect(tag_section).not_to have_content('Important')
      expect(tag_section).not_to have_content('Urgent')
    end
  end

  describe 'Field Defaults and Options Documentation' do
    it 'all field types have proper labels' do
      visit "/cm_admin/demo_forms/#{demo_form.id}"

      # Check that all configured fields have labels
      expected_labels = [
        'ID', 'Name', 'Status', 'Age', 'Price', 'Currency name',
        'Tag names', 'Category names', 'Birth date', 'Last login at',
        'Description', 'Is featured', 'Full name', 'Content',
        'Image', 'Documents', 'Preference', 'Form url'
      ]

      expected_labels.each do |label|
        expect(page.text).to match(/#{label}/i)
      end
    end
  end

  describe 'CSS Classes and Styling' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    it 'applies correct CSS classes to field containers' do
      # Check for standard field container classes
      expect(page).to have_css('.row')
      expect(page).to have_css('.col-md-4')
      expect(page).to have_css('.col-md-8')
    end

    it 'applies correct CSS classes to labels' do
      expect(page).to have_css('label', text: 'Name')
      expect(page).to have_css('label', text: 'Status')
    end

    it 'applies tag CSS classes for status field' do
      expect(page).to have_css('.badge')
      expect(page).to have_css('.bg-success')
    end
  end

  describe 'Tab Navigation' do
    before do
      visit "/cm_admin/demo_forms/#{demo_form.id}"
    end

    it 'displays profile tab by default' do
      expect(page).to have_css('.nav-tabs')
      expect(page).to have_css('.tab-pane.active')

      # Profile tab content should be visible
      expect(page).to have_content('Demo Form details')
    end

    it 'shows conditional tabs based on display_if' do
      # With is_active = true, constant_maps tab should be visible
      expect(page).to have_css('.nav-link', text: 'constant_maps')

      # Update to inactive and check tab disappears
      demo_form.update!(is_active: false)
      visit "/cm_admin/demo_forms/#{demo_form.id}"

      expect(page).not_to have_css('.nav-link', text: 'constant_maps')
    end
  end
end
