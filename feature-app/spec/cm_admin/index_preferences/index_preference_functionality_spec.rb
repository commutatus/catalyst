require 'rails_helper'

RSpec.describe 'Index Preferences - Functionality', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, user: user)
  end

  before do
    login_as(user)
  end

  describe 'Column Visibility Logic' do
    context 'when user has hidden some columns' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[id name],
          hidden_columns: %w[status user_id]
        )
      end

      it 'shows only visible columns in the table headers' do
        visit '/cm_admin/demo_forms'

        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
        end
      end

      it 'does not render hidden column headers' do
        visit '/cm_admin/demo_forms'

        within('thead') do
          expect(page).not_to have_content('STATUS')
        end
      end

      it 'does not render hidden column data' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_css('.bg-success', text: 'PUBLISHED')
      end

      it 'shows visible columns in the Shown section of the modal' do
        visit '/cm_admin/demo_forms'
        find('.column-btn').click

        within('#columnActionModal .visible-columns-wrapper') do
          expect(page).to have_content('Id')
          expect(page).to have_content('Name')
        end
      end

      it 'shows hidden columns in the Hidden section of the modal' do
        visit '/cm_admin/demo_forms'
        find('.column-btn').click

        within('#columnActionModal .hidden-columns-wrapper') do
          expect(page).to have_content('Status')
          expect(page).to have_content('User')
        end
      end

      it 'reveals the Hidden section when hidden columns exist' do
        visit '/cm_admin/demo_forms'
        find('.column-btn').click

        within('#columnActionModal') do
          expect(page).not_to have_css('.hidden-columns-wrapper.hidden')
          expect(page).to have_content('Hidden')
        end
      end
    end

    context 'when all columns are visible in preference' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[id name status user_id],
          hidden_columns: []
        )
      end

      it 'displays all column headers in the table' do
        visit '/cm_admin/demo_forms'

        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
          expect(page).to have_content('STATUS')
        end
      end

      it 'hides the Hidden section in the modal' do
        visit '/cm_admin/demo_forms'
        find('.column-btn').click

        within('#columnActionModal') do
          expect(page).to have_css('.hidden-columns-wrapper.hidden', visible: :all)
        end
      end
    end

    context 'when column order is customized' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[name id status user_id],
          hidden_columns: []
        )
      end

      it 'renders columns in the saved order in the table' do
        visit '/cm_admin/demo_forms'

        headers = all('thead th').map(&:text).reject(&:blank?)
        expect(headers.index('NAME')).to be < headers.index('ID')
      end

      it 'renders columns in the saved order in the modal Shown section' do
        visit '/cm_admin/demo_forms'
        find('.column-btn').click

        within('#columnActionModal .visible-columns-list') do
          items = all('[data-section="cm-index-preference-item-name"]').map(&:text)
          expect(items.index('Name')).to be < items.index('Id')
        end
      end
    end
  end

  describe 'Column Preference Persistence' do
    it 'creates a CmIndexPreference record after saving' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        find("input[data-behaviour='manage-column-checkbox'][value='status']").click
        click_button 'Save'
      end
      sleep 5
      expect(page).to have_content('Your preferences have been saved!')
      preference = CmIndexPreference.find_by(user_id: user.id, ar_model_name: 'DemoForm')
      expect(preference).to be_present
      expect(preference.hidden_columns).to include('status')
    end
  end

  describe 'User-specific Preferences' do
    before do
      CmIndexPreference.create!(
        user_id: user.id,
        ar_model_name: 'DemoForm',
        visible_columns: %w[id name],
        hidden_columns: %w[status user_id]
      )
    end

    it 'applies preferences only to the owning user' do
      visit '/cm_admin/demo_forms'

      within('thead') do
        expect(page).to have_content('NAME')
        expect(page).not_to have_content('STATUS')
      end
    end

    it 'does not affect other users index view' do
      login_as(other_user)
      visit '/cm_admin/demo_forms'

      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
      end
    end
  end

  describe 'New Fields Handling' do
    context 'when preference exists but does not include all current model columns' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[id name],
          hidden_columns: []
        )
      end

      it 'adds new fields to visible columns by default' do
        visit '/cm_admin/demo_forms'

        within('thead') do
          expect(page).to have_content('ID')
          expect(page).to have_content('NAME')
          expect(page).to have_content('STATUS')
        end
      end
    end

    context 'when preference has stale column names not in the model' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[id name nonexistent_column],
          hidden_columns: %w[status]
        )
      end

      it 'ignores stale column names and renders valid columns' do
        visit '/cm_admin/demo_forms'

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
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[id name status user_id],
          records_per_page: 50
        )
      end

      it 'displays the saved per-page value in the dropdown button' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_content('50 / Page')
      end

      it 'highlights the saved per-page option as active' do
        visit '/cm_admin/demo_forms'

        find('[data-section="per-page-dropdown"]').click

        expect(page).to have_css('[data-behaviour="cm-per-page"].active', text: '50')
      end
    end

    context 'with default per-page and enough records' do
      before do
        FactoryBot.create_list(:demo_form, 25, user: user)
      end

      it 'paginates records according to default per-page' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_css('.pagination-bar')
        expect(page).to have_content('Showing 1 to 20')
      end
    end

    context 'with custom per-page of 10 and enough records' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoForm',
          visible_columns: %w[id name status user_id],
          records_per_page: 10
        )
        FactoryBot.create_list(:demo_form, 15, user: user)
      end

      it 'paginates records according to saved per-page' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_content('10 / Page')
        expect(page).to have_content('Showing 1 to 10')
      end
    end
  end

  describe 'Default Column Visibility' do
    it 'displays all column headers in the index table' do
      visit '/cm_admin/demo_forms'

      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
      end
    end

    it 'displays record data for all visible columns' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_content(demo_form.id)
      expect(page).to have_content('Alpha Record')
      expect(page).to have_content('PUBLISHED')
    end

    it 'shows all columns in the Shown section of the modal' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal .visible-columns-list') do
        expect(page).to have_css('[data-section="cm-index-preference-item"]', minimum: 4)
      end
    end
  end
end
