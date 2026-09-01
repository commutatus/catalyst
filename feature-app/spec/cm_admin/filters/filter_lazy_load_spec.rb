require 'rails_helper'

RSpec.describe 'Filters - Lazy Load', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user, first_name: 'John', last_name: 'Doe') }
  let(:other_user) { FactoryBot.create(:admin_user, first_name: 'Jane', last_name: 'Smith') }

  before do
    login_as(user)
  end

  let!(:alpha_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, age: 25,
                                  user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
  end
  let!(:beta_form) do
    FactoryBot.create(:demo_form, name: 'Beta Record', status: :draft, age: 70,
                                  user: other_user, created_at: 1.year.ago, updated_at: 1.year.ago)
  end

  context 'page load without applied filter' do
    it 'does not render options inline for lazy filters' do
      visit '/cm_admin/demo_forms'

      lazy_container = find('[data-lazy-load="true"][data-db-column="user_id"]', match: :first, visible: false)
      expect(lazy_container).to be_present

      list_area = lazy_container.find('[data-behaviour="lazy-filter-list"]', visible: false)
      expect(list_area).not_to have_selector('[data-behaviour="select-option"]', visible: false)
    end

    it 'has the filter options URL data attribute' do
      visit '/cm_admin/demo_forms'

      lazy_container = find('[data-lazy-load="true"][data-db-column="user_id"]', match: :first, visible: false)
      expect(lazy_container['data-lazy-filter-url-value']).to be_present
    end
  end

  context 'filter_options endpoint' do
    it 'returns options as JSON' do
      visit '/cm_admin/demo_forms'

      page.execute_script("window._filterOptionsResponse = null;")
      page.execute_script(<<~JS)
        fetch('/cm_admin/demo_forms/filter_options?db_column=user_id')
          .then(r => r.json())
          .then(data => { window._filterOptionsResponse = data; });
      JS

      Timeout.timeout(5) do
        loop { break if page.evaluate_script('window._filterOptionsResponse') }
      end

      response = page.evaluate_script('window._filterOptionsResponse')
      expect(response).to be_present
      options = response['options']
      expect(options).to be_an(Array)
      expect(options.length).to be >= 2
      expect(options.first).to include('text', 'value')
    end

    it 'returns labels for specific values' do
      visit '/cm_admin/demo_forms'

      page.execute_script("window._filterLabelsResponse = null;")
      page.execute_script(<<~JS)
        fetch('/cm_admin/demo_forms/filter_options?db_column=user_id&values[]=#{user.id}')
          .then(r => r.json())
          .then(data => { window._filterLabelsResponse = data; });
      JS

      Timeout.timeout(5) do
        loop { break if page.evaluate_script('window._filterLabelsResponse') }
      end

      response = page.evaluate_script('window._filterLabelsResponse')
      expect(response).to be_present
      expect(response['labels']).to be_present
      expect(response['labels'][user.id.to_s]).to eq('John Doe')
    end
  end

  context 'with applied filter via URL' do
    it 'still filters records correctly' do
      visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{user.id}"

      expect(page).to have_content('Alpha Record')
      expect(page).not_to have_content('Beta Record')
    end

    it 'fetches and displays chip label via AJAX on page load' do
      visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{user.id}"

      using_wait_time(5) do
        expect(page).to have_content('John Doe')
      end
    end
  end

  context 'dropdown interaction' do
    it 'loads options when the dropdown is opened' do
      visit '/cm_admin/demo_forms'

      lazy_container = find('[data-lazy-load="true"][data-db-column="user_id"]', match: :first, visible: false)
      list_area = lazy_container.find('[data-behaviour="lazy-filter-list"]', visible: false)
      expect(list_area).not_to have_selector('[data-behaviour="select-option"]', visible: false)

      find('button.dropdown.btn-ghost', text: 'Filters').click
      filter_option = find('[data-behaviour="filter-option"][data-db-column="user_id"]', match: :first)
      filter_option.click

      filter_chip = find('[data-behaviour="filter-input"][data-db-column="user_id"]', match: :first)
      filter_chip.click

      using_wait_time(10) do
        expect(page).to have_selector('[data-behaviour="select-option"][data-db-column="user_id"]', minimum: 1, visible: false)
      end

      user_filter_container = find('[data-lazy-load="true"][data-db-column="user_id"]', match: :first, visible: false)
      list_area = user_filter_container.find('[data-behaviour="lazy-filter-list"]', visible: false)
      expect(list_area.text(:all)).to include('John Doe')
      expect(list_area.text(:all)).to include('Jane Smith')
    end

    it 'allows selecting an option after lazy load' do
      visit '/cm_admin/demo_forms'

      find('button.dropdown.btn-ghost', text: 'Filters').click
      filter_option = find('[data-behaviour="filter-option"][data-db-column="user_id"]', match: :first)
      filter_option.click

      filter_chip = find('[data-behaviour="filter-input"][data-db-column="user_id"]', match: :first)
      filter_chip.click

      using_wait_time(10) do
        expect(page).to have_selector('[data-behaviour="select-option"][data-db-column="user_id"]', minimum: 1, visible: false)
      end

      option = find('[data-behaviour="select-option"][data-db-column="user_id"] span', text: 'John Doe', match: :first, visible: false)
      page.execute_script("arguments[0].click();", option)

      using_wait_time(5) do
        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end
    end
  end
end
