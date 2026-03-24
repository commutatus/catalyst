require 'rails_helper'

RSpec.describe 'DemoForm Index Preference', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, user: user)
  end

  before do
    login_as(user)
  end

  def toggle_manage_column(column_name)
    find("input[data-behaviour='manage-column-checkbox'][value='#{column_name}']").click
  end

  describe 'Manage Columns modal UI elements' do
    before do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click
    end

    it 'displays the column management button on the index page' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('.column-btn')
    end

    it 'opens the manage columns modal when button is clicked' do
      expect(page).to have_css('#columnActionModal', visible: true)
    end

    it 'displays Manage Columns title in the modal header' do
      within('#columnActionModal') do
        expect(page).to have_css('.modal-title', text: 'Manage Columns')
      end
    end

    it 'displays close button in the modal header' do
      within('#columnActionModal .modal-header') do
        expect(page).to have_css('.btn-close')
      end
    end

    it 'displays Save button in the modal footer' do
      within('#columnActionModal .modal-footer') do
        expect(page).to have_button('Save')
      end
    end

    it 'displays Close button in the modal footer' do
      within('#columnActionModal .modal-footer') do
        expect(page).to have_button('Close')
      end
    end

    it 'displays search input for columns' do
      within('#columnActionModal') do
        expect(page).to have_css('#manage-column-search')
      end
    end

    it 'displays Shown heading for visible columns section' do
      within('#columnActionModal .visible-columns-wrapper') do
        expect(page).to have_content('Shown')
      end
    end

    it 'displays all column names in the Shown section' do
      within('#columnActionModal .visible-columns-wrapper') do
        expect(page).to have_content('Id')
        expect(page).to have_content('Name')
        expect(page).to have_content('Status')
        expect(page).to have_content('User')
      end
    end

    it 'hides the Hidden section when no columns are hidden' do
      within('#columnActionModal') do
        expect(page).to have_css('.hidden-columns-wrapper.hidden', visible: :all)
      end
    end

    it 'displays hidden fields for ar_model_name' do
      within('#columnActionModal') do
        expect(page).to have_css('input[name="cm_index_preference[ar_model_name]"]', visible: :all)
      end
    end

    it 'displays the form with correct css class' do
      within('#columnActionModal') do
        expect(page).to have_css('form.cm_index_preference_form')
      end
    end
  end

  describe 'Default column visibility (no preferences)' do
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

  describe 'Column visibility with saved preferences' do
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

  describe 'Saving column preferences via form submission' do
    it 'saves preferences and shows success notice after toggling a column off' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        toggle_manage_column('status')
        click_button 'Save'
      end

      expect(page).to have_content('Your preferences have been saved!', visible: :all)
    end

    it 'persists column visibility after saving preferences' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        toggle_manage_column('status')
        click_button 'Save'
      end

      expect(page).to have_content('Your preferences have been saved!', visible: :all)

      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).not_to have_content('STATUS')
      end
    end

    it 'creates a CmIndexPreference record after saving' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        toggle_manage_column('status')
        click_button 'Save'
      end

      expect(page).to have_content('Your preferences have been saved!', visible: :all)
      preference = CmIndexPreference.find_by(user_id: user.id, ar_model_name: 'DemoForm')
      expect(preference).to be_present
      expect(preference.hidden_columns).to include('status')
    end
  end

  describe 'Per-page preference' do
    it 'displays per-page dropdown with default value' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('[data-section="per-page-dropdown"]')
      expect(page).to have_content('20 / Page')
    end

    it 'displays all per-page options in the dropdown' do
      visit '/cm_admin/demo_forms'

      find('[data-section="per-page-dropdown"]').click

      [10, 20, 50, 100].each do |per_page|
        expect(page).to have_css("[data-behaviour='cm-per-page'][data-per-page='#{per_page}']")
      end
    end

    it 'highlights the default per-page option as active' do
      visit '/cm_admin/demo_forms'

      find('[data-section="per-page-dropdown"]').click

      expect(page).to have_css('[data-behaviour="cm-per-page"].active', text: '20')
    end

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

  describe 'Column preference is user-specific' do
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

  describe 'New fields handling' do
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

  describe 'First column behavior in modal' do
    before do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click
    end

    it 'marks the first column item as disabled' do
      within('#columnActionModal .visible-columns-list') do
        first_item = all('[data-section="cm-index-preference-item"]').first
        expect(first_item[:class]).to include('disabled-item')
      end
    end

    it 'uses fixed dragger for the first column' do
      within('#columnActionModal .visible-columns-list') do
        first_item = all('[data-section="cm-index-preference-item"]').first
        within(first_item) do
          expect(page).to have_css('.fixed.dragger-bar')
        end
      end
    end

    it 'uses draggable dragger for non-first columns' do
      within('#columnActionModal .visible-columns-list') do
        items = all('[data-section="cm-index-preference-item"]')
        within(items[1]) do
          expect(page).to have_css('.dragger.dragger-bar')
        end
      end
    end

    it 'does not add pointer class on the id column toggle' do
      within('#columnActionModal .visible-columns-list') do
        first_item = all('[data-section="cm-index-preference-item"]').first
        within(first_item) do
          manage_checkbox = find('input[data-behaviour="manage-column-checkbox"]', visible: :all)
          expect(manage_checkbox[:class]).not_to include('pointer')
        end
      end
    end

    it 'adds pointer class on non-id column toggles' do
      within('#columnActionModal .visible-columns-list') do
        items = all('[data-section="cm-index-preference-item"]')
        within(items[1]) do
          manage_checkbox = find('input[data-behaviour="manage-column-checkbox"]', visible: :all)
          expect(manage_checkbox[:class]).to include('pointer')
        end
      end
    end
  end

  describe 'JS interactions - column search in modal' do
    before do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click
    end

    it 'filters column items by search text' do
      within('#columnActionModal') do
        fill_in 'manage-column-search', with: 'Name'

        visible_items = all('[data-section="cm-index-preference-item"]', visible: true)
        visible_names = visible_items.map { |item| item.find('[data-section="cm-index-preference-item-name"]').text }
        expect(visible_names).to include('Name')
      end
    end

    it 'hides non-matching column items' do
      within('#columnActionModal') do
        fill_in 'manage-column-search', with: 'Name'

        hidden_items = all('[data-section="cm-index-preference-item"]', visible: false)
        expect(hidden_items.size).to be > 0
      end
    end

    it 'shows all items when search is cleared' do
      within('#columnActionModal') do
        search_input = find('#manage-column-search')
        search_input.set('Name')
        search_input.set('')

        visible_items = all('[data-section="cm-index-preference-item"]', visible: true)
        expect(visible_items.size).to eq(4)
      end
    end
  end

  describe 'JS interactions - toggling columns' do
    it 'moves column to Hidden section when toggled off' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        toggle_manage_column('status')

        within('.hidden-columns-wrapper') do
          expect(page).to have_content('Status')
        end
      end
    end

    it 'reveals Hidden section when first column is toggled off' do
      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        expect(page).to have_css('.hidden-columns-wrapper.hidden', visible: :all)

        toggle_manage_column('status')

        expect(page).not_to have_css('.hidden-columns-wrapper.hidden')
      end
    end

    it 'moves column back to Shown section when toggled on' do
      CmIndexPreference.create!(
        user_id: user.id,
        ar_model_name: 'DemoForm',
        visible_columns: %w[id name user_id],
        hidden_columns: %w[status]
      )

      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      toggle_manage_column('status')

      within('#columnActionModal .visible-columns-wrapper') do
        expect(page).to have_content('Status')
      end
    end

    it 'hides Hidden section when last hidden column is toggled on' do
      CmIndexPreference.create!(
        user_id: user.id,
        ar_model_name: 'DemoForm',
        visible_columns: %w[id name user_id],
        hidden_columns: %w[status]
      )

      visit '/cm_admin/demo_forms'
      find('.column-btn').click

      within('#columnActionModal') do
        expect(page).not_to have_css('.hidden-columns-wrapper.hidden')

        toggle_manage_column('status')

        expect(page).to have_css('.hidden-columns-wrapper.hidden', visible: :all)
      end
    end
  end

  describe 'Per-page dropdown data attributes' do
    it 'includes ar-model-name on per-page options' do
      visit '/cm_admin/demo_forms'

      find('[data-section="per-page-dropdown"]').click

      per_page_item = find('[data-behaviour="cm-per-page"]', match: :first)
      expect(per_page_item[:'data-ar-model-name']).to eq('DemoForm')
    end

    it 'includes route-name on per-page options' do
      visit '/cm_admin/demo_forms'

      find('[data-section="per-page-dropdown"]').click

      per_page_item = find('[data-behaviour="cm-per-page"]', match: :first)
      expect(per_page_item[:'data-route-name']).to eq('demo_forms')
    end

    it 'includes mount-path on per-page options' do
      visit '/cm_admin/demo_forms'

      find('[data-section="per-page-dropdown"]').click

      per_page_item = find('[data-behaviour="cm-per-page"]', match: :first)
      expect(per_page_item[:'data-mount-path']).to be_present
    end
  end
end
