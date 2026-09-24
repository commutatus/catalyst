require 'rails_helper'

RSpec.describe 'Index Preferences - Hidden By Default', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  # DemoFormDefault config: id, name, status, user_id visible; age is hidden_by_default

  describe 'Initial Table Render' do
    it 'does not render the hidden-by-default column header' do
      visit '/cm_admin/demo_form_defaults'

      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
        expect(page).not_to have_content('AGE')
      end
    end

    it 'does not render the hidden-by-default column data' do
      FactoryBot.create(:demo_form_default, name: 'Alpha Record', status: :published, age: 25,
                                            is_active: true, created_at: 1.day.ago, updated_at: 1.day.ago, user:)

      visit '/cm_admin/demo_form_defaults'

      expect(page).to have_content('Alpha Record')
      expect(all('tbody td').map(&:text)).not_to include('25')
    end
  end

  describe 'Manage Columns Modal' do
    it 'lists the hidden-by-default column in the Hidden section' do
      visit '/cm_admin/demo_form_defaults'
      find('.column-btn').click

      within('#columnActionModal .hidden-columns-wrapper') do
        expect(page).to have_content('Age')
      end
    end

    it 'keeps visible columns in the Shown section' do
      visit '/cm_admin/demo_form_defaults'
      find('.column-btn').click

      within('#columnActionModal .visible-columns-wrapper') do
        expect(page).to have_content('Id')
        expect(page).to have_content('Name')
        expect(page).to have_content('Status')
        expect(page).not_to have_content('Age')
      end
    end
  end

  describe 'Enabling a hidden-by-default column' do
    it 'persists the column as visible after save and reload' do
      visit '/cm_admin/demo_form_defaults'
      find('.column-btn').click

      within('#columnActionModal') do
        find("input[data-behaviour='manage-column-checkbox'][value='age']").click
        click_button 'Save'
      end

      expect(page).to have_content('Your preferences have been saved!', wait: 5)

      preference = CmIndexPreference.find_by(user_id: user.id, ar_model_name: 'DemoFormDefault')
      expect(preference.visible_columns).to include('age')
      expect(preference.hidden_columns).not_to include('age')

      visit '/cm_admin/demo_form_defaults'

      within('thead') do
        expect(page).to have_content('AGE')
      end
    end
  end

  describe 'Existing Preferences' do
    context 'when a saved preference predates the hidden-by-default column' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoFormDefault',
          visible_columns: %w[id name status user_id],
          hidden_columns: []
        )
      end

      it 'keeps the hidden-by-default column hidden as a new field' do
        visit '/cm_admin/demo_form_defaults'

        within('thead') do
          expect(page).to have_content('ID')
          expect(page).not_to have_content('AGE')
        end
      end

      it 'lists it in the Hidden section of the modal' do
        visit '/cm_admin/demo_form_defaults'
        find('.column-btn').click

        within('#columnActionModal .hidden-columns-wrapper') do
          expect(page).to have_content('Age')
        end
      end
    end

    context 'when a saved preference explicitly includes the column' do
      before do
        CmIndexPreference.create!(
          user_id: user.id,
          ar_model_name: 'DemoFormDefault',
          visible_columns: %w[id name status user_id age],
          hidden_columns: []
        )
      end

      it 'respects the user preference over the default' do
        visit '/cm_admin/demo_form_defaults'

        within('thead') do
          expect(page).to have_content('AGE')
        end
      end
    end
  end

  describe 'Reset to Default' do
    before do
      CmIndexPreference.create!(
        user_id: user.id,
        ar_model_name: 'DemoFormDefault',
        visible_columns: %w[id name status user_id age],
        hidden_columns: []
      )
    end

    it 'restores the hidden-by-default state after reset' do
      visit '/cm_admin/demo_form_defaults'

      within('thead') do
        expect(page).to have_content('AGE')
      end

      find('.column-btn').click

      within('#columnActionModal') do
        click_button 'Reset to Default'
        click_button 'Confirm Reset'
      end

      expect(page).to have_content('Your preferences have been reset to default.')

      within('thead') do
        expect(page).not_to have_content('AGE')
        expect(page).to have_content('NAME')
      end
    end
  end
end
