require 'rails_helper'

RSpec.describe 'Roles & Permissions - Index', type: :system do
  include Warden::Test::Helpers

  before { User.delete_all }
  before { CmPermission.delete_all }
  before { CmRole.delete_all }

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  context 'CmRole' do
    let(:extra_role_count) { 1 }

    context 'with roles' do
      let!(:admin_role) do
        FactoryBot.create(:cm_role, name: 'Admin Role', default_redirect_path: '/cm_admin/users',
                                    created_at: 1.day.ago, updated_at: 1.day.ago)
      end
      let!(:user_role) do
        FactoryBot.create(:cm_role, name: 'User Role', default_redirect_path: '/cm_admin/demo_forms',
                                    created_at: 1.year.ago, updated_at: 1.year.ago)
      end

      context 'page elements' do
        it 'displays correct page title' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_content('Roles & Permissions')
        end

        it 'displays search input with correct placeholder' do
          visit '/cm_admin/cm_roles'

          search_input = find('[data-behaviour="input-search"]')
          expect(search_input).to be_present
          expect(search_input[:placeholder]).to eq('Search')
        end

        it 'displays Add button' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_link('Add')
        end

        it 'displays bulk action dropdown' do
          visit '/cm_admin/cm_roles'

          first('input[data-behaviour="bulk-action-checkbox"]').check
          expect(page).to have_button('Export')
        end

        it 'displays Import button' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_link('Import')
        end
      end

      context 'table columns' do
        it 'displays Name column' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_content('NAME')
          expect(page).to have_content('Admin Role')
          expect(page).to have_content('User Role')
        end

        it 'displays Created At column with formatted date' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_content('CREATED AT')
          expect(page).to have_content(1.day.ago.strftime('%d %b, %Y'))
        end

        it 'displays Updated At column with formatted date' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_content('UPDATED AT')
          expect(page).to have_content(1.day.ago.strftime('%d %b, %Y'))
        end

        it 'displays record count' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_content("#{2 + extra_role_count} roles found")
        end
      end

      context 'sorting buttons' do
        it 'displays sort buttons for Created At and Updated At' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_css('[data-behaviour="sort-button-toggle"]')
        end
      end

      context 'row actions' do
        it 'displays view action for each role' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_css("a[href*='/cm_admin/cm_roles/#{admin_role.id}']")
          expect(page).to have_css("a[href*='/cm_admin/cm_roles/#{user_role.id}']")
        end
      end

      context 'bulk selection' do
        it 'displays bulk checkbox for each row' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_css('input[data-behaviour="bulk-action-checkbox"]', count: 2 + extra_role_count)
        end

        it 'displays select all checkbox in header' do
          visit '/cm_admin/cm_roles'

          expect(page).to have_css('input[data-behaviour="bulk-action-select-all"]')
        end
      end

      context 'CRUD operations' do
        it 'creates a new role with valid attributes' do
          visit '/cm_admin/cm_roles'
          click_link 'Add'

          fill_in 'Name', with: 'New Test Role'
          fill_in 'cm_role_default_redirect_path', with: '/cm_admin/users'
          click_button 'Submit'

          expect(page).to have_content('New Test Role')
          expect(CmRole.find_by(name: 'New Test Role')).to be_present
        end

        it 'shows validation error when creating role with invalid redirect path' do
          visit '/cm_admin/cm_roles'
          click_link 'Add'

          fill_in 'Name', with: 'Invalid Path Role'
          fill_in 'cm_role_default_redirect_path', with: '/invalid/path'
          click_button 'Submit'

          expect(page).to have_content('Default redirect path should be valid rails path')
        end

        it 'edits an existing role' do
          visit '/cm_admin/cm_roles'
          find("a[href*='/cm_admin/cm_roles/#{admin_role.id}']").click

          click_link 'Edit'
          fill_in 'Name', with: 'Updated Admin Role'
          fill_in 'cm_role_default_redirect_path', with: '/cm_admin/demo_forms'
          click_button 'Submit'

          expect(page).to have_content('Updated Admin Role')
          expect(admin_role.reload.name).to eq('Updated Admin Role')
          expect(admin_role.reload.default_redirect_path).to eq('/cm_admin/demo_forms')
        end

        it 'views role details on show page' do
          visit '/cm_admin/cm_roles'
          find("a[href*='/cm_admin/cm_roles/#{admin_role.id}']").click

          expect(page).to have_content('Admin Role')
          expect(page).to have_content('/cm_admin/users')
          expect(page).to have_content('Profile')
          expect(page).to have_content('Permissions')
          expect(page).to have_content('History')
        end

        it 'deletes a role' do
          visit '/cm_admin/cm_roles'

          rows = all('tbody tr')

          admin_row = rows.find { |row| row.text.include?('Admin Role') }

          admin_row.hover

          admin_row.find('[data-bs-toggle="dropdown"]').click

          find('.popup-option.text-danger', text: 'Delete').click

          click_button 'Delete'
          expect(page).not_to have_content('Admin Role')
          expect(CmRole.find_by(id: admin_role.id)).to be_nil
        end
      end
    end

    context 'empty state' do
      it 'displays empty state when no roles exist' do
        visit '/cm_admin/cm_roles'

        expect(page).to have_content("#{extra_role_count} role found")
      end
    end
  end
end
