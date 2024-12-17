require 'rails_helper'

RSpec.describe 'CM Admin User Management', type: :system do
  include Warden::Test::Helpers

  let(:cm_role) { FactoryBot.create(:cm_role) }
  let(:users) { FactoryBot.create_list(:user, 5, cm_role: cm_role) }
  let(:user) { users.first }

  before do
    login_as(user, scope: :user)
  end

  describe 'User Create form' do
    before do
      visit cm_admin.cm_new_user_path
    end

    describe 'fields display' do
      it 'displays email field correctly' do
        expect(page).to have_field('user[email]', type: 'text', disabled: false)
      end

      it 'displays first name field correctly' do
        expect(page).to have_field('user[first_name]', type: 'text', disabled: false)
      end

      it 'displays last name field correctly' do
        expect(page).to have_field('user[last_name]', type: 'text', disabled: false)
      end
    end

    describe 'role field' do
      it 'displays user role field with selected default option' do
        expect(page).to have_select('user[cm_role_id]', options: ['Select Role', 'Admin'], selected: 'Select Role')
      end
    end

    describe 'CSS classes' do
      it 'renders components with correct CSS' do
        email_input = find('input[name="user[email]"]')
        expect(email_input[:class]).to include('field-control')

        first_name_input = find('input[name="user[first_name]"]')
        expect(first_name_input[:class]).to include('field-control')

        last_name_input = find('input[name="user[last_name]"]')
        expect(last_name_input[:class]).to include('field-control')

        role_select = find('select[name="user[cm_role_id]"]')
        expect(role_select[:class].split(' ')).to include('field-control', 'select-2')
      end
    end
  end

  describe 'User Edit form' do
    before do
      visit cm_admin.cm_edit_user_path(user.id)
    end

    describe 'fields display' do
      it 'displays the email field correctly' do
        expect(page).to have_field('user[email]', type: 'text', disabled: false, with: user.email)
      end

      it 'displays the first name field correctly' do
        expect(page).to have_field('user[first_name]', type: 'text', disabled: false, with: user.first_name)
      end

      it 'displays the last name field correctly' do
        expect(page).to have_field('user[last_name]', type: 'text', disabled: false, with: user.last_name)
      end
    end

    describe 'role field' do
      it 'displays the user role field with selected user role' do
        expect(page).to have_select('user[cm_role_id]', options: ['Select Role', 'Admin'], selected: user.cm_role.name)
      end
    end

    describe 'CSS classes' do
      it 'renders components with correct CSS' do
        email_input = find('input[name="user[email]"]')
        expect(email_input[:class]).to include('field-control')

        first_name_input = find('input[name="user[first_name]"]')
        expect(first_name_input[:class]).to include('field-control')

        last_name_input = find('input[name="user[last_name]"]')
        expect(last_name_input[:class]).to include('field-control')

        role_select = find('select[name="user[cm_role_id]"]')
        expect(role_select[:class].split(' ')).to include('field-control', 'select-2')
      end
    end

    describe 'update message' do
      it 'successfully updates the user and shows the correct message' do
        fill_in 'user[last_name]', with: 'Updated Last Name'
        click_button 'Save'
        expect(user.reload.last_name).to eq('Updated Last Name')
        expect(page).to have_css('.cm-toast-container .toast-body', text: 'User was updated', visible: true, wait: 5)
      end
    end
  end

  describe 'User Show form' do
    before do
      visit cm_admin.cm_show_user_path(user.id)
    end

    it 'displays the user email correctly' do
      expect(page).to have_content(user.email)
    end

    it 'displays the user first name correctly' do
      expect(page).to have_content(user.first_name)
    end

    it 'displays the user last name correctly' do
      expect(page).to have_content(user.last_name)
    end

    it 'displays the user role correctly' do
      expect(page).to have_content(user.cm_role.name)
    end

    it 'displays the edit user link correctly' do
      expect(page).to have_link('Edit', href: cm_admin.cm_edit_user_path(user.id))
    end

    it 'displays the delete user modal and link correctly' do
      find("a[data-bs-toggle='modal'][data-bs-target='#UserDestroyModal-#{user.id}']").click
      expect(page).to have_selector("form[action='#{cm_admin.cm_destroy_user_path(user.id)}?from_action=show'] button", text: 'Destroy')
    end
  end
end
