require 'rails_helper'

RSpec.describe 'DemoForm Filters', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let(:from_date) { 2.days.ago.strftime('%Y-%m-%d') }
  let(:to_date) { Date.today.strftime('%Y-%m-%d') }

  let!(:alpha_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, age: 25,
                                  user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
  end
  let!(:beta_form) do
    FactoryBot.create(:demo_form, name: 'Beta Record', status: :draft, age: 70,
                                  user: other_user, created_at: 1.year.ago, updated_at: 1.year.ago)
  end
  let!(:gamma_form) do
    FactoryBot.create(:demo_form, name: 'Gamma Record', status: :rejected, age: 40,
                                  user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
  end

  before do
    login_as(user)
  end

  describe 'Filter UI elements' do
    it 'displays the search input on the index page' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('[data-behaviour="input-search"]')
    end

    it 'displays the Filters dropdown button' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_button('Filters')
    end

    it 'shows filter options in the Filters dropdown' do
      visit '/cm_admin/demo_forms'

      find('button', text: 'Filters').click

      expect(page).to have_css('[data-behaviour="filter-option"]', minimum: 1)
    end

    it 'displays filter chips for active filters' do
      visit "/cm_admin/demo_forms?filters[multi_select][status][]=published"

      expect(page).to have_css('.filter-chip')
    end
  end

  describe 'Search filter' do
    it 'filters records by name' do
      visit '/cm_admin/demo_forms?filters[search]=Alpha'

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
      expect(page).not_to have_content('Gamma Record')
    end

    it 'returns no results for non-matching search' do
      visit '/cm_admin/demo_forms?filters[search]=NonExistentXYZ'

      expect(page).to have_content('0 demo forms found')
    end

    it 'is case insensitive' do
      visit '/cm_admin/demo_forms?filters[search]=alpha'

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
    end

    it 'supports partial match' do
      visit '/cm_admin/demo_forms?filters[search]=Alph'

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
    end

    it 'populates search input with the applied search value' do
      visit '/cm_admin/demo_forms?filters[search]=Alpha'

      search_input = find('[data-behaviour="input-search"]')
      expect(search_input.value).to eq('Alpha')
    end

    it 'filters records by typing into search input' do
      visit '/cm_admin/demo_forms'

      fill_in_search_field('Alpha Record')

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
    end
  end

  describe 'Multi-select filter (status)' do
    it 'filters by single status via URL' do
      visit "/cm_admin/demo_forms?filters[multi_select][status][]=draft"

      expect(page).to have_content('Beta Record')
      expect(page).not_to have_content('Alpha Record')
      expect(page).not_to have_content('Gamma Record')
    end

    it 'filters by multiple statuses via URL' do
      visit "/cm_admin/demo_forms?filters[multi_select][status][]=draft&filters[multi_select][status][]=rejected"

      expect(page).to have_content('Beta Record')
      expect(page).to have_content('Gamma Record')
      expect(page).not_to have_content('Alpha Record')
    end

    it 'shows all records when no status filter is applied' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('Beta Record')
      expect(page).to have_content('Gamma Record')
    end

    it 'displays the status filter chip when applied' do
      visit "/cm_admin/demo_forms?filters[multi_select][status][]=published"

      expect(page).to have_css('.filter-chip')
      expect(page).to have_content('Status')
    end
  end

  describe 'Single-select filter (user_id)' do
    it 'filters by user_id via URL' do
      visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{user.id}"

      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('Gamma Record')
      expect(page).not_to have_content('Beta Record')
    end

    it 'shows the other users form when filtering by other user' do
      visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{other_user.id}"

      expect(page).to have_content('Beta Record')
      expect(page).not_to have_content('Alpha Record')
      expect(page).not_to have_content('Gamma Record')
    end

    it 'displays the user filter chip when applied' do
      visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{user.id}"

      expect(page).to have_css('.filter-chip')
      expect(page).to have_content('User')
    end
  end

  describe 'Range filter (age)' do
    it 'filters by age range via URL' do
      visit "/cm_admin/demo_forms?filters[range][age]=18+to+30"

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Gamma Record')
      expect(page).not_to have_content('Beta Record')
    end

    it 'includes records at the boundary values' do
      visit "/cm_admin/demo_forms?filters[range][age]=40+to+80"

      expect(page).to have_content('Gamma Record')
      expect(page).to have_content('Beta Record')
      expect(page).not_to have_content('Alpha Record')
    end

    it 'displays the age filter chip when applied' do
      visit "/cm_admin/demo_forms?filters[range][age]=18+to+30"

      expect(page).to have_css('.filter-chip')
      expect(page).to have_content('Age')
    end
  end

  describe 'Date filter (created_at)' do
    it 'filters by created_at date range via URL' do
      visit "/cm_admin/demo_forms?filters[date][created_at]=#{from_date}+to+#{to_date}"

      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('Gamma Record')
      expect(page).not_to have_content('Beta Record')
    end

    it 'displays the created_at filter chip when applied' do
      visit "/cm_admin/demo_forms?filters[date][created_at]=#{from_date}+to+#{to_date}"

      expect(page).to have_css('.filter-chip')
      expect(page).to have_content('Created At')
    end
  end

  describe 'Date filter (updated_at)' do
    it 'filters by updated_at date range via URL' do
      visit "/cm_admin/demo_forms?filters[date][updated_at]=#{from_date}+to+#{to_date}"

      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('Gamma Record')
      expect(page).not_to have_content('Beta Record')
    end
  end

  describe 'Combined filters' do
    it 'applies search and multi-select filters together' do
      visit "/cm_admin/demo_forms?filters[search]=Record&filters[multi_select][status][]=published"

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
      expect(page).not_to have_content('Gamma Record')
    end

    it 'applies status and range filters together' do
      visit "/cm_admin/demo_forms?filters[multi_select][status][]=published&filters[range][age]=20+to+30"

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
      expect(page).not_to have_content('Gamma Record')
    end
  end

  describe 'Clear filters' do
    it 'shows clear all button when filters are applied' do
      visit '/cm_admin/demo_forms?filters[search]=Alpha'

      expect(page).to have_css('.clear-btn')
      expect(page).to have_content('Clear all')
    end

    it 'hides clear all button when no filters are applied' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('.clear-btn.hidden', visible: :all)
    end

    it 'removes filters when visiting with clear_filters param' do
      visit '/cm_admin/demo_forms?clear_filters=true'

      expect(page).to have_css('.clear-btn.hidden', visible: :all)
    end

    it 'clears all filters when clear all button is clicked' do
      visit '/cm_admin/demo_forms?filters[search]=Alpha'

      expect(page).to have_content('Alpha Record')

      find('.clear-btn').click

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Clear all', wait: 5)
    end
  end

  describe 'Empty filter handling' do
    it 'returns all records when search filter is empty' do
      visit '/cm_admin/demo_forms?filters[search]='

      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('Beta Record')
      expect(page).to have_content('Gamma Record')
    end

    it 'handles invalid filter params gracefully' do
      visit '/cm_admin/demo_forms?filters[invalid_type]=test'

      expect(page).to have_content('Demo Form')
    end
  end

  describe 'filter_with custom scope' do
    it 'filters age range using custom scope with filter_with' do
      visit "/cm_admin/demo_forms?filters[range][age]=20+to+30"

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
      expect(page).not_to have_content('Gamma Record')
    end

    it 'handles partial age range using custom scope' do
      visit "/cm_admin/demo_forms?filters[range][age]=30+to+"

      expect(page).not_to have_content('Alpha Record')
      expect(page).to have_content('Beta Record')
      expect(page).to have_content('Gamma Record')
    end
  end
end
