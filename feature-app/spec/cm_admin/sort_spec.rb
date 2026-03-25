require 'rails_helper'

RSpec.describe 'Sort', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  describe 'User Index Sort' do
    let(:user) do
      FactoryBot.create(:admin_user, first_name: 'Admin', last_name: 'Auth',
                                     email: 'admin_auth@example.com',
                                     created_at: 10.days.ago, updated_at: 10.days.ago)
    end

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

    describe 'Sort UI element presence' do
      it 'displays the sort dropdown button' do
        visit '/cm_admin/users'

        expect(page).to have_css('button.sort-button')
      end

      it 'displays the sort column select inside the dropdown menu' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        expect(page).to have_css('select[data-behaviour="sort-column"]')
      end

      it 'displays ascending and descending radio buttons' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        expect(page).to have_css('input[type="radio"][value="asc"][data-behaviour="sort-direction"]', visible: :all)
        expect(page).to have_css('input[type="radio"][value="desc"][data-behaviour="sort-direction"]', visible: :all)
        expect(page).to have_css('label[for="asc"]', text: 'Ascending')
        expect(page).to have_css('label[for="desc"]', text: 'Descending')
      end

      it 'displays the reset sort button inside the dropdown' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        expect(page).to have_css('[data-behaviour="reset-sort"]', text: 'Reset')
      end

      it 'lists configured sort columns as select options' do
        visit '/cm_admin/users'

        find('button.sort-button').click

        within('select[data-behaviour="sort-column"]') do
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

    describe 'Default sort order' do
      it 'sorts by created_at descending by default' do
        visit '/cm_admin/users'

        new_idx, mid_idx, old_idx = row_positions(user_new.full_name, user_mid.full_name, user_old.full_name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end
    end

    describe 'Sort via URL query params' do
      it 'sorts by created_at ascending when sort_column=created_at&sort_direction=asc' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=asc'

        old_idx, mid_idx, new_idx = row_positions(user_old.full_name, user_mid.full_name, user_new.full_name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end

      it 'sorts by created_at descending when sort_column=created_at&sort_direction=desc' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=desc'

        new_idx, mid_idx, old_idx = row_positions(user_new.full_name, user_mid.full_name, user_old.full_name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end

      it 'sorts by updated_at ascending when sort_column=updated_at&sort_direction=asc' do
        visit '/cm_admin/users?sort_column=updated_at&sort_direction=asc'

        mid_idx, new_idx, old_idx = row_positions(user_mid.full_name, user_new.full_name, user_old.full_name)

        expect(mid_idx).to be < new_idx
        expect(new_idx).to be < old_idx
      end

      it 'sorts by updated_at descending when sort_column=updated_at&sort_direction=desc' do
        visit '/cm_admin/users?sort_column=updated_at&sort_direction=desc'

        old_idx, new_idx, mid_idx = row_positions(user_old.full_name, user_new.full_name, user_mid.full_name)

        expect(old_idx).to be < new_idx
        expect(new_idx).to be < mid_idx
      end

      it 'reflects the sort column in the sort button label via URL params' do
        visit '/cm_admin/users?sort_column=updated_at&sort_direction=asc'

        expect(page).to have_css('.sort-column-label', text: 'Last Updated At')
      end

      it 'shows ascending icon when sort_direction=asc' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=asc'

        expect(page).to have_css('[data-behaviour="sort-column-icon"] .fa-arrow-up-short-wide', visible: :all)
      end

      it 'shows descending icon when sort_direction=desc' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=desc'

        expect(page).to have_css('[data-behaviour="sort-column-icon"] .fa-arrow-down-short-wide', visible: :all)
      end
    end

    describe 'Sort combined with filters' do
      it 'maintains sort order when a search filter is also applied' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=asc&filters[search]=example.com'

        old_idx, mid_idx, new_idx = row_positions(user_old.full_name, user_mid.full_name, user_new.full_name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end

      it 'applies sort to filtered results' do
        visit "/cm_admin/users?sort_column=updated_at&sort_direction=desc&filters[search]=#{user_old.email}"

        expect(page).to have_content(user_old.full_name)
        expect(page).not_to have_content(user_mid.full_name)
        expect(page).not_to have_content(user_new.full_name)
      end
    end

    describe 'Sort JS interactions' do
      it 'reorders records when sort column is changed via dropdown' do
        visit '/cm_admin/users'

        expect(page).to have_content(user_new.full_name)

        find('button.sort-button').click
        select 'Last Updated At', from: 'sort_column'

        expect(page).to have_content(user_old.full_name)
      end

      it 'reorders records when sort direction radio is clicked' do
        visit '/cm_admin/users?sort_column=created_at&sort_direction=desc'

        new_idx, old_idx = row_positions(user_new.full_name, user_old.full_name)
        expect(new_idx).to be < old_idx

        find('button.sort-button').click
        find('label[for="asc"]').click

        expect(page).to have_content(user_old.full_name)
      end
    end
  end

  describe 'Constant Index Sort' do
    let!(:const_a) { FactoryBot.create(:constant, name: 'Alpha Constant', created_at: 3.days.ago, override_position: 1) }
    let!(:const_b) { FactoryBot.create(:constant, name: 'Beta Constant', created_at: 2.days.ago, override_position: 3) }
    let!(:const_c) { FactoryBot.create(:constant, name: 'Gamma Constant', created_at: 1.day.ago, override_position: 2) }

    describe 'Sort UI element presence' do
      it 'displays sort columns configured at model level' do
        visit '/cm_admin/constants'

        find('button.sort-button').click

        within('select[data-behaviour="sort-column"]') do
          expect(page).to have_css('option', text: 'Created At')
          expect(page).to have_css('option', text: 'Position')
        end
      end
    end

    describe 'Default sort order' do
      it 'sorts by created_at descending by default' do
        visit '/cm_admin/constants?filters[search]=Constant'

        gamma_idx, beta_idx, alpha_idx = row_positions(const_c.name, const_b.name, const_a.name)

        expect(gamma_idx).to be < beta_idx
        expect(beta_idx).to be < alpha_idx
      end
    end

    describe 'Sort by position column via URL params' do
      it 'sorts by position ascending' do
        visit '/cm_admin/constants?sort_column=position&sort_direction=asc'

        alpha_idx, gamma_idx, beta_idx = row_positions(const_a.name, const_c.name, const_b.name)

        expect(alpha_idx).to be < gamma_idx
        expect(gamma_idx).to be < beta_idx
      end

      it 'sorts by position descending' do
        visit '/cm_admin/constants?sort_column=position&sort_direction=desc&filters[search]=Constant'

        beta_idx, gamma_idx, alpha_idx = row_positions(const_b.name, const_c.name, const_a.name)

        expect(beta_idx).to be < gamma_idx
        expect(gamma_idx).to be < alpha_idx
      end
    end

    describe 'Sort by created_at column via URL params' do
      it 'sorts by created_at ascending' do
        visit '/cm_admin/constants?sort_column=created_at&sort_direction=asc'

        alpha_idx, beta_idx, gamma_idx = row_positions(const_a.name, const_b.name, const_c.name)

        expect(alpha_idx).to be < beta_idx
        expect(beta_idx).to be < gamma_idx
      end
    end

    describe 'Sort combined with filters' do
      it 'sorts by position while filtering by search' do
        visit '/cm_admin/constants?sort_column=position&sort_direction=asc&filters[search]=Constant'

        alpha_idx, gamma_idx, beta_idx = row_positions(const_a.name, const_c.name, const_b.name)

        expect(alpha_idx).to be < gamma_idx
        expect(gamma_idx).to be < beta_idx
      end
    end
  end

  describe 'DemoForm Index Sort' do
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

    describe 'Sort UI element presence for default sort columns' do
      it 'displays sort dropdown with auto-generated columns' do
        visit '/cm_admin/demo_forms'

        find('button.sort-button').click

        within('select[data-behaviour="sort-column"]') do
          expect(page).to have_css('option', text: 'Created at')
          expect(page).to have_css('option', text: 'Updated at')
        end
      end
    end

    describe 'Default sort order' do
      it 'sorts by created_at descending by default' do
        visit '/cm_admin/demo_forms'

        new_idx, mid_idx, old_idx = row_positions(form_new.name, form_mid.name, form_old.name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end
    end

    describe 'Sort via URL query params' do
      it 'sorts by created_at ascending' do
        visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=asc'

        old_idx, mid_idx, new_idx = row_positions(form_old.name, form_mid.name, form_new.name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end

      it 'sorts by updated_at ascending' do
        visit '/cm_admin/demo_forms?sort_column=updated_at&sort_direction=asc'

        mid_idx, new_idx, old_idx = row_positions(form_mid.name, form_new.name, form_old.name)

        expect(mid_idx).to be < new_idx
        expect(new_idx).to be < old_idx
      end

      it 'sorts by updated_at descending' do
        visit '/cm_admin/demo_forms?sort_column=updated_at&sort_direction=desc'

        old_idx, new_idx, mid_idx = row_positions(form_old.name, form_new.name, form_mid.name)

        expect(old_idx).to be < new_idx
        expect(new_idx).to be < mid_idx
      end
    end

    describe 'Sort combined with search filter' do
      it 'applies sort to filtered results via URL params' do
        visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=asc&filters[search]=Form'

        old_idx, mid_idx, new_idx = row_positions(form_old.name, form_mid.name, form_new.name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end
    end

    describe 'Sort JS interactions' do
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

  describe 'Empty and invalid sort parameters' do
    let!(:demo_form) { FactoryBot.create(:demo_form, name: 'Edge Case Form', user: user) }

    it 'handles empty sort_column param gracefully' do
      visit '/cm_admin/demo_forms?sort_column=&sort_direction=asc'

      expect(page).to have_content(demo_form.name)
    end

    it 'falls back to default sort when an invalid sort_column is provided' do
      visit '/cm_admin/demo_forms?sort_column=nonexistent_column&sort_direction=asc'

      expect(page).to have_content(demo_form.name)
    end

    it 'handles missing sort_direction param by using default direction' do
      visit '/cm_admin/demo_forms?sort_column=created_at'

      expect(page).to have_content(demo_form.name)
    end

    it 'handles sort params with no other records present' do
      DemoForm.destroy_all

      visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=asc'

      expect(page).to have_content('0 demo forms found')
    end
  end

  describe 'Sort direction icon display' do
    let!(:demo_form) { FactoryBot.create(:demo_form, name: 'Icon Test Form', user: user) }

    it 'displays descending icon when default direction is desc' do
      visit '/cm_admin/users'

      expect(page).to have_css('[data-behaviour="sort-column-icon"] .fa-arrow-down-short-wide', visible: :all)
    end

    it 'displays ascending icon when sort_direction is asc' do
      visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=asc'

      expect(page).to have_css('[data-behaviour="sort-column-icon"] .fa-arrow-up-short-wide', visible: :all)
    end

    it 'displays descending icon when sort_direction is desc' do
      visit '/cm_admin/demo_forms?sort_column=created_at&sort_direction=desc'

      expect(page).to have_css('[data-behaviour="sort-column-icon"] .fa-arrow-down-short-wide', visible: :all)
    end
  end

  describe 'Sort select state reflects URL params' do
    let!(:demo_form) { FactoryBot.create(:demo_form, name: 'Select State Form', user: user) }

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
  end
end
