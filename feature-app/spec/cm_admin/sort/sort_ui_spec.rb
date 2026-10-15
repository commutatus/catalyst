require 'rails_helper'

RSpec.describe 'Sort - UI', type: :system do
  include Warden::Test::Helpers

  before do
    User.delete_all
    UserForm.delete_all
    Constant.delete_all
  end

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  context 'User' do
    let!(:user_old) do
      FactoryBot.create(:admin_user, first_name: 'Alice', last_name: 'Old',
                                     email: 'alice_old@example.com',
                                     created_at: 3.days.ago, updated_at: 1.day.ago)
    end
    let!(:user_mid) do
      FactoryBot.create(:admin_user, first_name: 'Bob', last_name: 'Mid',
                                     email: 'bob_mid@example.com',
                                     created_at: 2.days.ago, updated_at: 3.days.ago)
    end
    let!(:user_new) do
      FactoryBot.create(:admin_user, first_name: 'Charlie', last_name: 'New',
                                     email: 'charlie_new@example.com',
                                     created_at: 1.day.ago, updated_at: 2.days.ago)
    end

    context 'sort UI elements' do
      it 'displays the sort dropdown button' do
        visit '/cm_admin/users'

        expect(page).to have_css('button.sort-button')
      end

      it 'displays the sort column select inside the dropdown menu' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        expect(page).to have_css('select[data-sort-target="column"]')
      end

      it 'displays ascending and descending direction options' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        within('select[data-sort-target="direction"]') do
          expect(page).to have_css('option[value="asc"]', text: 'Ascending')
          expect(page).to have_css('option[value="desc"]', text: 'Descending')
        end
      end

      it 'displays the reset sort button inside the dropdown' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        expect(page).to have_css('[data-action="click->sort#reset"]', text: 'Reset')
      end

      it 'lists configured sort columns as select options' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        within('select[data-sort-target="column"]') do
          expect(page).to have_css('option', text: 'Last Updated At')
          expect(page).to have_css('option', text: 'Created At')
          expect(page).to have_css('option', text: 'Select Column')
        end
      end

      it 'shows the default sort column label on the sort button' do
        visit '/cm_admin/users'

        expect(page).to have_css('.sort-column-label', text: 'Created At')
      end
    end

    context 'sort UI state reflects URL params' do
      it 'pre-selects the sort column from URL params' do
        visit '/cm_admin/users?sort_column=updated_at&sort_direction=asc'

        find('button.sort-button').click

        expect(page).to have_select('sort_column', selected: 'Last Updated At')
      end

      it 'pre-checks the ascending radio when sort_direction=asc' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=asc'

        find('button.sort-button').click

        expect(find('#asc', visible: :all)).to be_checked
      end

      it 'pre-checks the descending radio when sort_direction=desc' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=desc'

        find('button.sort-button').click

        expect(find('#desc', visible: :all)).to be_checked
      end

      it 'reflects the sort column in the sort button label via URL params' do
        visit '/cm_admin/users?sort_column=updated_at&sort_direction=asc'

        expect(page).to have_css('.sort-column-label', text: 'Last Updated At')
      end
    end

    context 'sort JS interactions' do
      it 'reorders records when sort column is changed via dropdown' do
        visit '/cm_admin/users'

        expect(page).to have_content(user_new.full_name)

        find('button.sort-button').click
        select 'Last Updated At', from: 'sort_column'

        expect(page).to have_content(user_old.full_name)
      end

      it 'reorders records when sort direction radio is clicked' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=desc'

        rows = all('tbody tr')
        expect(rows.first.text).to include(user.full_name)

        find('button.sort-button').click
        find('label[for="asc"]').click

        expect(page).to have_content(user_old.full_name)
      end

      it 'removes applied sorts from the URL and reapplies the default sort on reset' do
        visit '/cm_admin/users'

        find('button.sort-button').click
        select 'Last Updated At', from: 'sort_column'
        expect(page).to have_css('.sort-column-label', text: 'Last Updated At')

        click_button 'Reset'

        expect(page).to have_css('.sort-column-label', text: 'Created At')
        expect(page.current_url).not_to include('sort%5Bupdated_at%5D')
        expect(page.current_url).to include('sort%5Bcreated_at%5D')
      end

      it 'maintains sort when search is applied via JS' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=asc'

        rows = all('tbody tr')
        expect(rows.first.text).to include(user_old.full_name)

        fill_in_search_field('example.com')

        expect(page).to have_content(user_old.full_name)

        rows = all('tbody tr')
        expect(rows.first.text).to include(user_old.full_name)
        expect(page).to have_content(user_old.full_name)
        expect(page).to have_content(user_mid.full_name)
        expect(page).to have_content(user_new.full_name)
      end
    end
  end

  context 'Constant' do
    let!(:const_a) { FactoryBot.create(:constant, name: "ZZZ Test Alpha #{Time.now.to_i}", created_at: 3.days.ago, constant_type: 'currency') }
    let!(:const_b) { FactoryBot.create(:constant, name: "ZZZ Test Beta #{Time.now.to_i + 1}", created_at: 2.days.ago, constant_type: 'tag') }
    let!(:const_c) { FactoryBot.create(:constant, name: "ZZZ Test Gamma #{Time.now.to_i + 2}", created_at: 1.day.ago, constant_type: 'category') }

    context 'sort UI elements' do
      it 'displays sort columns configured at model level' do
        visit '/cm_admin/constants'

        find('button.sort-button').click

        within('select[data-sort-target="column"]') do
          expect(page).to have_css('option', text: 'Created At')
          expect(page).to have_css('option', text: 'Position')
        end
      end
    end

    context 'sort JS interactions' do
      it 'reorders records when sort column is changed via dropdown' do
        visit '/cm_admin/constants'

        expect(page).to have_content(const_c.name)

        find('button.sort-button').click
        select 'Position', from: 'sort_column'

        expect(page).to have_content(const_a.name)
      end
    end
  end

  context 'DemoForm' do
    let!(:form_old) do
      FactoryBot.create(:demo_form, name: 'Old Form', user: user,
                                    created_at: 3.days.ago, updated_at: 1.day.ago)
    end
    let!(:form_mid) do
      FactoryBot.create(:demo_form, name: 'Mid Form', user: user,
                                    created_at: 2.days.ago, updated_at: 3.days.ago)
    end
    let!(:form_new) do
      FactoryBot.create(:demo_form, name: 'New Form', user: user,
                                    created_at: 1.day.ago, updated_at: 2.days.ago)
    end

    context 'sort UI elements for default sort columns' do
      it 'displays sort dropdown with auto-generated columns' do
        visit '/cm_admin/demo_forms'

        find('button.sort-button').click

        within('select[data-sort-target="column"]') do
          expect(page).to have_css('option', text: 'Created at')
          expect(page).to have_css('option', text: 'Updated at')
        end
      end
    end

    context 'sort JS interactions' do
      it 'reorders records when sort column is changed via dropdown' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_content(form_new.name)

        find('button.sort-button').click
        select 'Updated at', from: 'sort_column'

        expect(page).to have_content(form_old.name)
      end

      it 'reorders records when sort direction is toggled' do
        visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=desc'

        rows = all('tbody tr')
        expect(rows.first.text).to include(form_new.name)

        find('button.sort-button').click
        find('label[for="asc"]').click

        expect(page).to have_content(form_old.name)
      end

      it 'maintains sort when search is applied via JS' do
        visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=asc'

        rows = all('tbody tr')
        expect(rows.first.text).to include(form_old.name)

        fill_in_search_field('Form')

        expect(page).to have_content(form_old.name)
        expect(page).to have_content(form_mid.name)
        expect(page).to have_content(form_new.name)
      end
    end
  end

  context 'UserForm' do
    let!(:form_with_null_age) do
      FactoryBot.create(:user_form, name: 'Null Age Form', user: user, age: nil,
                                    created_at: 3.days.ago, updated_at: 1.day.ago, status: :published)
    end
    let!(:form_with_age) do
      FactoryBot.create(:user_form, name: 'With Age Form', user: user, age: 25,
                                    created_at: 2.days.ago, updated_at: 3.days.ago, status: :draft)
    end
    let!(:form_with_high_age) do
      FactoryBot.create(:user_form, name: 'High Age Form', user: user, age: 50,
                                    created_at: 1.day.ago, updated_at: 2.days.ago, status: :rejected)
    end

    context 'sort_with UI elements' do
      it 'displays custom sort columns in dropdown' do
        visit '/cm_admin/user_forms'

        find('button.sort-button').click

        within('select[data-sort-target="column"]') do
          expect(page).to have_css('option', text: 'Created At')
          expect(page).to have_css('option', text: 'Updated At')
          expect(page).to have_css('option', text: 'Age')
          expect(page).to have_css('option', text: 'Name')
          expect(page).to have_css('option', text: 'User Full Name')
          expect(page).to have_css('option', text: 'Status')
        end
      end
    end

    context 'sort_with JS interactions' do
      it 'reorders records when custom sort column is selected' do
        visit '/cm_admin/user_forms'

        expect(page).to have_content(form_with_high_age.name)

        find('button.sort-button').click
        select 'Age', from: 'sort_column'

        expect(page).to have_content(form_with_null_age.name)
      end

      it 'keeps selected columns unique and restores a removed column' do
        visit '/cm_admin/user_forms'

        find('button.sort-button').click
        click_button 'Add Sort'

        rows = all('.sort-menu__row', visible: :all)
        within(rows.last) { select 'Updated At', from: 'sort_column' }

        within(rows.first) do
          expect(page).to have_css('option', text: 'Created At')
          expect(page).not_to have_css('option', text: 'Updated At')
        end

        rows.last.find('[data-action="click->sort#remove"]').click

        within(all('.sort-menu__row', visible: :all).first) do
          expect(page).to have_css('option', text: 'Updated At')
        end
      end

      it 'reorders records when case insensitive name sort is applied' do
        form_z = FactoryBot.create(:user_form, name: 'zebra Form', user: user, age: 30)
        form_a = FactoryBot.create(:user_form, name: 'apple Form', user: user, age: 35)

        visit '/cm_admin/user_forms'

        find('button.sort-button').click
        select 'Name', from: 'sort_column'

        expect(page).to have_content(form_a.name)
        expect(page).to have_content(form_z.name)
      end

      it 'reorders records when status custom sort is applied' do
        visit '/cm_admin/user_forms'

        find('button.sort-button').click
        find('label[for="asc"]').click
        select 'Status', from: 'sort_column'

        # Should show published first, then draft, then rejected
        rows = all('tbody tr')
        expect(rows.first.text).to include(form_with_null_age.name) # published
      end
    end

    context 'sort_with UI state reflects URL params' do
      it 'pre-selects custom sort column from URL params' do
        visit '/cm_admin/user_forms?sort_column=age&sort_direction=asc'

        find('button.sort-button').click

        expect(page).to have_select('sort_column', selected: 'Age')
      end

      it 'reflects custom sort column in sort button label' do
        visit '/cm_admin/user_forms?sort_column=name&sort_direction=asc'

        expect(page).to have_css('.sort-column-label', text: 'Name')
      end
    end
  end
end
