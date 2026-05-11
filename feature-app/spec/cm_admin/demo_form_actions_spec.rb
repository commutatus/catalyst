require 'rails_helper'

RSpec.describe 'DemoForm Actions', type: :system do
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

  describe 'custom actions' do
    describe 'modal display type with member route and patch verb' do
      let!(:draft_form) do
        FactoryBot.create(:demo_form, :draft, name: 'Draft Form', age: 25,
                                 currency_id: currency.id, user_id: user.id)
      end

      it 'displays approve action for draft forms' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        draft_row = rows.find { |row| row.text.include?('Draft Form') }

        draft_row.hover
        draft_row.find('.btn-ghost.dropdown-toggle').click

        expect(page).to have_selector('.popup-option', text: 'Approve')
      end

      it 'opens modal when approve action is clicked' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        draft_row = rows.find { |row| row.text.include?('Draft Form') }

        draft_row.hover
        draft_row.find('.btn-ghost.dropdown-toggle').click

        find('.popup-option', text: 'Approve').click

        expect(page).to have_content('Approve Demo Form')
        expect(page).to have_content('Are you sure you want to approve this demo form?')
      end

      it 'approves the form when confirmed' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        draft_row = rows.find { |row| row.text.include?('Draft Form') }

        draft_row.hover
        draft_row.find('.btn-ghost.dropdown-toggle').click
        find('.popup-option', text: 'Approve').click
        click_button 'Approve'

        sleep(1)
        expect(draft_form.reload.status).to eq('published')
      end
    end

    describe 'button display type with member route and post verb' do
      let!(:inactive_form) do
        FactoryBot.create(:demo_form, name: 'Inactive Form', age: 30, is_active: false,
                                 currency_id: currency.id, user_id: user.id)
      end

      it 'displays activate action for inactive forms' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        inactive_row = rows.find { |row| row.text.include?('Inactive Form') }

        inactive_row.hover
        inactive_row.find('.btn-ghost.dropdown-toggle').click

        expect(page).to have_selector('.popup-option', text: 'Activate')
      end

      it 'activates the form when button is clicked' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        inactive_row = rows.find { |row| row.text.include?('Inactive Form') }

        inactive_row.hover
        inactive_row.find('.btn-ghost.dropdown-toggle').click
        find('.popup-option', text: 'Activate').click

        sleep(1)
        expect(inactive_form.reload.is_active).to be true
      end

      it 'does not display activate action for active forms' do
        active_form = FactoryBot.create(:demo_form, name: 'Active Form', age: 35, is_active: true,
                                                  currency_id: currency.id, user_id: user.id)

        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        active_row = rows.find { |row| row.text.include?('Active Form') }

        active_row.hover
        active_row.find('.btn-ghost.dropdown-toggle').click

        expect(page).not_to have_selector('.popup-option', text: 'Activate')
      end
    end

    describe 'form_modal display type' do
      let!(:form) do
        FactoryBot.create(:demo_form, name: 'Test Form', age: 28,
                                 currency_id: currency.id, user_id: user.id)
      end

      it 'displays assign user action' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        form_row = rows.find { |row| row.text.include?('Test Form') }

        form_row.hover
        form_row.find('.btn-ghost.dropdown-toggle').click

        expect(page).to have_selector('.popup-option', text: 'Assign User')
      end

      it 'opens form modal when assign user action is clicked' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        form_row = rows.find { |row| row.text.include?('Test Form') }

        form_row.hover
        form_row.find('.btn-ghost.dropdown-toggle').click
        find('.popup-option', text: 'Assign User').click

        expect(page).to have_content('Select User')
        expect(page).to have_content('This will assign a new user to the demo form.')
      end

      it 'displays user selection dropdown in modal' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        form_row = rows.find { |row| row.text.include?('Test Form') }

        form_row.hover
        form_row.find('.btn-ghost.dropdown-toggle').click
        find('.popup-option', text: 'Assign User').click

        expect(page).to have_css('input[name="demo_form[user_id]"][type="radio"]')
      end

      it 'updates user when form is submitted' do
        new_user = FactoryBot.create(:admin_user, first_name: 'Jane', last_name: 'Doe')
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        form_row = rows.find { |row| row.text.include?('Test Form') }

        form_row.hover
        form_row.find('.btn-ghost.dropdown-toggle').click
        find('.popup-option', text: 'Assign User').click

        choose new_user.full_name, allow_label_click: true
        click_button 'Assign'

        sleep(1)
        expect(form.reload.user_id).to eq(new_user.id)
      end
    end

    describe 'collection route' do
      before do
        FactoryBot.create_list(:demo_form, 3, currency_id: currency.id, user_id: user.id)
      end

      it 'displays export all action as button on index page' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_button('Export All')
      end
    end

    describe 'display_if condition' do
      let!(:draft_form) do
        FactoryBot.create(:demo_form, :draft, name: 'Draft Form', age: 25,
                                 currency_id: currency.id, user_id: user.id)
      end
      let!(:published_form) do
        FactoryBot.create(:demo_form, :published, name: 'Published Form', age: 30,
                                   currency_id: currency.id, user_id: user.id)
      end

      it 'displays approve action only for draft forms' do
        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        draft_row = rows.find { |row| row.text.include?('Draft Form') }

        draft_row.hover
        draft_row.find('.btn-ghost.dropdown-toggle').click
        expect(page).to have_selector('.popup-option', text: 'Approve')

        visit '/cm_admin/demo_forms'

        rows = all('tbody tr')
        published_row = rows.find { |row| row.text.include?('Published Form') }

        published_row.hover
        published_row.find('.btn-ghost.dropdown-toggle').click
        expect(page).not_to have_selector('.popup-option', text: 'Approve')
      end
    end
  end


  describe 'icon styles' do
    let!(:inactive_form) do
      FactoryBot.create(:demo_form, name: 'Inactive Form', age: 30, is_active: false,
                               currency_id: currency.id, user_id: user.id)
    end

    it 'displays icons with correct classes in dropdown' do
      visit '/cm_admin/demo_forms'

      rows = all('tbody tr')
      form_row = rows.find { |row| row.text.include?('Inactive Form') }

      form_row.hover
      form_row.find('.btn-ghost.dropdown-toggle').click

      expect(page).to have_selector('.popup-option .fa-circle-check')
      expect(page).to have_selector('.popup-option .fa-power-off')
    end
  end

  describe 'alert types in modals' do
    let!(:form) do
      FactoryBot.create(:demo_form, name: 'Test Form', age: 28,
                               currency_id: currency.id, user_id: user.id)
    end

    it 'displays info alert in assign user modal' do
      visit '/cm_admin/demo_forms'

      rows = all('tbody tr')
      form_row = rows.find { |row| row.text.include?('Test Form') }

      form_row.hover
      form_row.find('.btn-ghost.dropdown-toggle').click
      find('.popup-option', text: 'Assign User').click

      expect(page).to have_content('This will assign a new user to the demo form.')
    end

    it 'displays warning alert in bulk status update modal' do
      FactoryBot.create_list(:demo_form, 2, currency_id: currency.id, user_id: user.id)
      visit '/cm_admin/demo_forms'

      first('input[data-behaviour="bulk-action-checkbox"]').check
      expect(page).to have_selector('.bulk-action-bar:not(.hidden)')

      find('.bulk-action-bar .dropdown-toggle').click
      find('.bulk-action-item', text: 'Update Status').click

      expect(page).to have_content('You are updating the status for multiple demo forms.')
    end
  end
end
