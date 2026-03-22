require 'rails_helper'

RSpec.describe 'Role and Permissions Page', type: :system do
  include Warden::Test::Helpers

  let(:admin_role) { FactoryBot.create(:cm_role, :with_full_permissions) }
  let(:user) { FactoryBot.create(:user, cm_role: admin_role) }

  before do
    login_as(user)
  end

  describe 'Managing Role Permissions' do
    it 'toggles on platform settings and verifies it in sidebar' do
      visit '/cm_admin/cm_roles'

      row = find("#row-#{admin_role.id}")
      row.click_link(admin_role.name)

      click_link 'Permissions'

      platform_section = find('.form-container', text: 'Platform Setting')

      within platform_section do
        find('[data-behaviour="permission-toggle"]').click
        find('[data-behaviour="permission-check-all"]').click
      end

      find('input[type="submit"][value="Save Changes"]').click

      expect(page).to have_link('Platform Settings')
    end
  end
end
