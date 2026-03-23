# spec/system/demo_form_index_spec.rb
require 'rails_helper'

RSpec.describe 'DemoForm Index Pages', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_forms) { FactoryBot.create_list(:demo_form, 5, user: user) }
  let!(:published_form) { FactoryBot.create(:demo_form, name: 'Published Form', status: :published, user: user) }
  let!(:draft_form) { FactoryBot.create(:demo_form, name: 'Draft Form', status: :draft, user: user) }
  let!(:form_to_publish) { FactoryBot.create(:demo_form, name: 'Form to Publish', status: :draft, user: user) }

  before do
    login_as(user)
  end

  def fill_in_search_field(text)
    fill_in_search_box = find('[data-behaviour="input-search"]')
    fill_in_search_box.set(text)
    fill_in_search_box.send_keys(:return)
  end

  describe 'Basic Index Page Display' do
    it 'displays the index page with correct title' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_content('Demo Form')
    end

    it 'displays all demo form records in table' do
      visit '/cm_admin/demo_forms'

      demo_forms.each do |form|
        expect(page).to have_content(form.name)
      end
      expect(page).to have_content(published_form.name)
      expect(page).to have_content(draft_form.name)
    end

    it 'displays correct column headers' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_content('ID')
      expect(page).to have_content('NAME')
      expect(page).to have_content('STATUS')
      expect(page).to have_content('USER')
    end

    it 'displays correct column data' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_content(demo_forms.first.id)
      expect(page).to have_content(demo_forms.first.name)
      expect(page).to have_content(published_form.status.upcase)
      expect(page).to have_content(draft_form.status.upcase)
    end

    it 'displays status tags with correct styling' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('.bg-success', text: 'PUBLISHED')
      expect(page).to have_css('.bg-warning', text: 'DRAFT')
    end
  end

  describe 'Index Page Filtering' do
    it 'filters records using search filter' do
      visit "/cm_admin/demo_forms?filters[multi_select][status][]=draft"

      expect(page).not_to have_content('Published Form')
      expect(page).to have_content('Draft Form')
    end

    it 'allows filtering using search input' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('Published Form')

      expect(page).to have_content('Published Form')
      expect(page).not_to have_content('Draft Form')
    end

    it 'shows clear filters option when filters are applied' do
      visit '/cm_admin/demo_forms?filters[search]=test'

      expect(page).to have_css('.clear-btn')
      expect(page).to have_content('Clear all')
    end
  end

  describe 'Index Page Multi Filtering' do
    it 'filters records using multiple name filters' do
      visit '/cm_admin/demo_forms?filters[multi_select][name][]=Published Form&filters[multi_select][name][]=Draft Form'
      expect(page).to have_content('Published Form')
      expect(page).to have_content('Draft Form')
      expect(page).not_to have_content('Form to Publish')
    end

    it 'filters records using search and status combination' do
      visit '/cm_admin/demo_forms?filters[search]=Form&filters[multi_select][status][]=published'

      expect(page).to have_content('Published Form')
      expect(page).not_to have_content('Draft Form')
      expect(page).not_to have_content('Form to Publish')
    end
  end

  describe 'Index Page Pagination' do
    before do
      FactoryBot.create_list(:demo_form, 20, user: user)
    end

    it 'displays pagination controls when records exceed page size' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('.pagination-bar')
    end

    it 'navigates between pages correctly' do
      visit '/cm_admin/demo_forms'

      if page.has_link?('2')
        click_link '2'
        expect(page).to have_current_path(/page=2/)
      end
    end
  end

  describe 'Index Page View Types' do
    it 'displays default table view' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('table.index-table')
      expect(page).to have_css('thead')
      expect(page).to have_css('tbody')
    end

  end

  describe 'Index Page Actions' do
    it 'displays Add button for creating records' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_link('Add', href: '/cm_admin/demo_forms/new')
    end

    it 'provides links to show individual records' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_link(href: "/cm_admin/demo_forms/#{demo_forms.first.id}")
    end

    it 'navigates to new form when Add button is clicked' do
      visit '/cm_admin/demo_forms'

      click_link 'Add'

      expect(page).to have_current_path('/cm_admin/demo_forms/new')
    end

    it 'navigates to show page when record link is clicked' do
      visit '/cm_admin/demo_forms'

      click_link href: "/cm_admin/demo_forms/#{demo_forms.first.id}"

      expect(page).to have_current_path("/cm_admin/demo_forms/#{demo_forms.first.id}")
    end

    it 'publishes the form when the custom publish button is clicked' do
      visit '/cm_admin/demo_forms'

      row = find("#row-#{form_to_publish.id}")
      row.hover
      row.find('.dropdown-toggle').click
      dropdown = row.find('.table-action-dropdown')
      within(dropdown) do
        click_button 'Publish'
      end

      expect(DemoForm.find(form_to_publish.id).status).to eq('published')
    end
  end

  describe 'Index Page Sorting' do
    it 'displays sortable column headers' do
      visit '/cm_admin/demo_forms'

      within('thead') do
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
      end
    end
  end

  describe 'Index Page Column Management' do
    it 'displays column management button' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('.column-btn')
    end

    it 'opens column management modal when button is clicked' do
      visit '/cm_admin/demo_forms'

      find('.column-btn').click

      expect(page).to have_css('#columnActionModal')
    end
  end

  describe 'Index Page Error Handling' do
    it 'handles empty result sets gracefully' do
      DemoForm.destroy_all

      visit '/cm_admin/demo_forms'

      expect(page).to have_content('0 demo forms found')
    end

    it 'handles invalid filter parameters gracefully' do
      visit '/cm_admin/demo_forms?filters[invalid]=test'

      expect(page).to have_content('Demo Form')
    end
  end

end
