require 'rails_helper'

RSpec.describe 'Filters - UI (active_by_default)', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  context 'without filter_with (DemoFormDefault)' do
    let!(:alpha_form) do
      FactoryBot.create(:demo_form_default, name: 'Alpha Record', status: :published, age: 25,
                                            user: user, is_active: true, created_at: 1.day.ago, updated_at: 1.day.ago)
    end
    let!(:beta_form) do
      FactoryBot.create(:demo_form_default, name: 'Beta Record', status: :draft, age: 70,
                                            user: other_user, is_active: false, created_at: 1.year.ago, updated_at: 1.year.ago)
    end
    let!(:gamma_form) do
      FactoryBot.create(:demo_form_default, name: 'Gamma Record', status: :rejected, age: 40,
                                            user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    context 'search filter (active_by_default)' do
      it 'pre-populates search input with default value on page load' do
        visit '/cm_admin/demo_form_defaults'

        search_input = find('input[data-filter-target="searchInput"]')
        expect(search_input.value).to eq('Alpha')
      end

      it 'shows only matching records on initial load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end
    end

    context 'multi_select filter (active_by_default)' do
      it 'shows only default-selected status records on initial load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end

      it 'displays filter chip for default multi_select on page load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Status')
      end
    end

    context 'single_select filter (active_by_default)' do
      it 'shows only active records matching the default is_active on initial load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'displays filter chip for default single_select on page load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Is Active')
      end
    end

    context 'range filter (active_by_default)' do
      it 'shows only records within default age range on initial load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end

      it 'displays filter chip for default range on page load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Age')
      end
    end

    context 'date filter (active_by_default)' do
      it 'shows only records within default date range on initial load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'displays filter chip for default date on page load' do
        visit '/cm_admin/demo_form_defaults'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Created At')
      end
    end
  end

  context 'with filter_with (DemoFormDefaultFilterWith)' do
    let!(:alpha_form) do
      FactoryBot.create(:demo_form_default_filter_with, name: 'Alpha Record', status: :published, age: 25,
                                                        user: user, is_active: true, created_at: 1.day.ago, updated_at: 1.day.ago)
    end
    let!(:beta_form) do
      FactoryBot.create(:demo_form_default_filter_with, name: 'Beta Record', status: :draft, age: 70,
                                                        user: other_user, is_active: false, created_at: 1.year.ago, updated_at: 1.year.ago)
    end
    let!(:gamma_form) do
      FactoryBot.create(:demo_form_default_filter_with, name: 'Gamma Record', status: :rejected, age: 40,
                                                        user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    context 'search filter (active_by_default + filter_with)' do
      it 'pre-populates search input with default value using custom scope' do
        visit '/cm_admin/demo_form_default_filter_withs'

        search_input = find('input[data-filter-target="searchInput"]')
        expect(search_input.value).to eq('Alpha')
      end

      it 'shows only matching records via custom scope on initial load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end
    end

    context 'multi_select filter (active_by_default + filter_with)' do
      it 'shows only default-selected status records via custom scope on initial load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end

      it 'displays filter chip for default multi_select on page load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Status')
      end
    end

    context 'single_select filter (active_by_default + filter_with)' do
      it 'shows only active records matching default is_active via custom scope on initial load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'displays filter chip for default single_select on page load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Is Active')
      end
    end

    context 'range filter (active_by_default + filter_with)' do
      it 'shows only records within default age range via custom scope on initial load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end

      it 'displays filter chip for default range on page load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Age')
      end
    end

    context 'date filter (active_by_default + filter_with)' do
      it 'shows only records within default date range via custom scope on initial load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'displays filter chip for default date on page load' do
        visit '/cm_admin/demo_form_default_filter_withs'

        expect(page).to have_css('.filter-chip')
        expect(page).to have_content('Created At')
      end
    end
  end
end
