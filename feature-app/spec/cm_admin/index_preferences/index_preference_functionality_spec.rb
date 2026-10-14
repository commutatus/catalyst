require 'rails_helper'

RSpec.describe 'Index Preferences - Functionality', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, user: user)
  end

  before do
    login_as(user)
  end

  after do
    # The same browser tab is reused across examples — clear the seeded
    # sessionStorage view state so it does not leak into the next test.
    page.execute_script('sessionStorage.clear()')
  rescue StandardError
    nil
  end

  # Loads the index once so the storage key can be read off the modal, seeds
  # the sessionStorage view state, then reloads so it takes effect.
  def visit_index_with_view_state(**state)
    visit '/cm_admin/demo_forms'
    seed_index_view_state(**state)
    visit '/cm_admin/demo_forms'
    # A saved per_page triggers a replace Turbo visit once the page boots —
    # wait for it to settle before interacting with the page.
    expect(page).to have_content("#{state[:per_page]} / Page") if state[:per_page]
  end

  describe 'Column Visibility Logic' do
    context 'when user has hidden some columns' do
      before do
        visit_index_with_view_state(visible: %w[id name], hidden: %w[status user_id])
      end

      it 'shows only visible columns in the table headers' do
        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
        end
      end

      it 'does not render hidden column headers' do
        within('thead') do
          expect(page).not_to have_content('STATUS')
        end
      end

      it 'does not render hidden column data' do
        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_css('.cm-badge-green', text: 'PUBLISHED')
      end

      it 'shows visible columns in the Shown section of the modal' do
        find('.column-btn').click

        within('#columnActionModal .visible-columns-wrapper') do
          expect(page).to have_content('Id')
          expect(page).to have_content('Name')
        end
      end

      it 'shows hidden columns in the Hidden section of the modal' do
        find('.column-btn').click

        within('#columnActionModal .hidden-columns-wrapper') do
          expect(page).to have_content('Status')
          expect(page).to have_content('User')
        end
      end

      it 'reveals the Hidden section when hidden columns exist' do
        find('.column-btn').click

        within('#columnActionModal') do
          expect(page).to have_css('.hidden-columns-wrapper', visible: true)
          expect(page).to have_content('Hidden')
        end
      end
    end

    context 'when all columns are visible in view state' do
      before do
        visit_index_with_view_state(visible: %w[id name status email user_id], hidden: [])
      end

      it 'displays all column headers in the table' do
        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
          expect(page).to have_content('STATUS')
        end
      end

      it 'hides the Hidden section in the modal' do
        find('.column-btn').click

        within('#columnActionModal') do
          expect(page).to have_css('.hidden-columns-wrapper.hidden', visible: :all)
        end
      end
    end

    context 'when column order is customized' do
      before do
        visit_index_with_view_state(visible: %w[name id status email user_id], hidden: [])
      end

      it 'renders columns in the saved order in the table' do
        headers = all('thead th').map(&:text).reject(&:blank?)
        expect(headers.index('NAME')).to be < headers.index('ID')
      end

      it 'renders columns in the saved order in the modal Shown section' do
        find('.column-btn').click

        within('#columnActionModal .visible-columns-list') do
          items = all('[data-section="cm-index-preference-item-name"]').map(&:text)
          expect(items.index('Name')).to be < items.index('Id')
        end
      end
    end
  end

  describe 'Column Preference Persistence' do
    it 'stores the applied columns in view state and hides them in the table' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        find("input[data-behaviour='manage-column-checkbox'][value='status']").click
        click_button 'Apply'
      end

      within('thead') do
        expect(page).not_to have_content('STATUS')
      end
      expect(index_view_state.dig('columns', 'hidden')).to include('status')
    end

    it 'persists column visibility across navigation' do
      visit_index_with_view_state(visible: %w[id name], hidden: %w[status user_id])

      visit '/cm_admin/cm_roles'
      visit '/cm_admin/demo_forms'

      within('thead') do
        expect(page).to have_content('NAME')
        expect(page).not_to have_content('STATUS')
      end
    end
  end

  describe 'New Fields Handling' do
    context 'when view state does not include all current model columns' do
      before do
        visit_index_with_view_state(visible: %w[id name], hidden: [])
      end

      it 'adds new fields to visible columns by default' do
        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
          expect(page).to have_content('STATUS')
        end
      end
    end

    context 'when view state has stale column names not in the model' do
      before do
        visit_index_with_view_state(visible: %w[id name nonexistent_column], hidden: %w[status])
      end

      it 'ignores stale column names and renders valid columns' do
        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
          expect(page).not_to have_content('NONEXISTENT')
        end
      end
    end
  end

  describe 'Per-page Logic' do
    context 'when user has custom per-page preference' do
      before do
        visit_index_with_view_state(per_page: 50)
      end

      it 'displays the saved per-page value in the dropdown button' do
        expect(page).to have_content('50 / Page')
      end

      it 'highlights the saved per-page option as active' do
        find('[data-section="per-page-dropdown"]').click

        expect(page).to have_css('[data-behaviour="cm-per-page"].active', text: '50')
      end
    end

    context 'with default per-page and enough records' do
      before do
        FactoryBot.create_list(:demo_form, 25, user: user)
        visit '/cm_admin/demo_forms'
      end

      it 'paginates records according to default per-page' do
        expect(page).to have_css('.pagination-bar')
        expect(page).to have_content('Showing 1 to 20')
      end
    end

    context 'with custom per-page of 10 and enough records' do
      before do
        FactoryBot.create_list(:demo_form, 15, user: user)
        visit_index_with_view_state(per_page: 10)
      end

      it 'paginates records according to saved per-page' do
        expect(page).to have_content('10 / Page')
        expect(page).to have_content('Showing 1 to 10')
      end
    end
  end

  describe 'Reset Column Preferences' do
    before do
      visit_index_with_view_state(visible: %w[id name], hidden: %w[status user_id], per_page: 50)
    end

    it 'displays a Reset to default button in the modal footer' do
      find('.column-btn').click

      within('#columnActionModal .modal-footer') do
        expect(page).to have_button('Reset to default')
      end
    end

    it 'clears the view state and restores default columns when clicked' do
      within('thead') do
        expect(page).not_to have_content('STATUS')
      end

      find('.column-btn').click

      within('#columnActionModal') do
        click_button 'Reset to default'
      end

      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
        expect(page).to have_content('USER')
      end

      expect(index_view_state['columns']).to be_nil
    end

    it 'restores default column order after reset' do
      find('.column-btn').click

      within('#columnActionModal') do
        click_button 'Reset to default'
      end

      headers = all('thead th').map(&:text).reject(&:blank?)
      expect(headers.index('ID')).to be < headers.index('NAME')
    end

    it 'restores default per-page value after reset' do
      expect(page).to have_content('50 / Page')

      find('.column-btn').click

      within('#columnActionModal') do
        click_button 'Reset to default'
      end

      expect(page).to have_content('20 / Page')
    end

    it 'shows the default configuration when the modal is reopened after reset' do
      find('.column-btn').click

      within('#columnActionModal') do
        click_button 'Reset to default'
      end

      find('.column-btn').click

      within('#columnActionModal .visible-columns-wrapper') do
        expect(page).to have_content('Id')
        expect(page).to have_content('Name')
        expect(page).to have_content('Status')
        expect(page).to have_content('User')
      end
    end

    it 'does not display the Reset to default button when no view state exists' do
      page.execute_script('sessionStorage.clear()')
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal .modal-footer') do
        expect(page).not_to have_button('Reset to default')
      end
    end
  end

  describe 'Default Column Visibility' do
    before do
      visit '/cm_admin/demo_forms'
    end

    it 'displays all column headers in the index table' do
      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
      end
    end

    it 'displays record data for all visible columns' do
      expect(page).to have_content(demo_form.id)
      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('PUBLISHED')
    end

    it 'shows all columns in the Shown section of the modal' do
      find('.column-btn').click

      within('#columnActionModal .visible-columns-list') do
        expect(page).to have_css('[data-section="cm-index-preference-item"]', minimum: 4)
      end
    end
  end
end
