require 'rails_helper'

RSpec.describe 'Page Views - Functionality', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, user: user)
  end

  before do
    login_as(user)
  end

  # Waits for Bootstrap's open transition to finish; interactions during it are ignored
  def open_modal(modal_id, trigger)
    page.execute_script(<<~JS, modal_id)
      const modal = document.getElementById(arguments[0]);
      modal.dataset.shown = 'false';
      modal.addEventListener('shown.bs.modal', () => { modal.dataset.shown = 'true' }, { once: true });
    JS
    find(trigger).click
    expect(page).to have_css("##{modal_id}[data-shown='true']")
  end

  def open_manage_columns
    open_modal('columnActionModal', '.column-btn')
  end

  # A default view is applied automatically when the index page is visited
  def create_default_view(owner: user, **attributes)
    CtPageView.create!(
      owner: owner,
      name: 'My View',
      ar_model_name: 'DemoForm',
      associated_ar_model_name: '',
      is_default: true,
      **attributes
    )
  end

  describe 'Column Visibility Logic' do
    context 'when the default view hides some columns' do
      before do
        create_default_view(visible_columns: %w[id name], hidden_columns: %w[status user_id])
      end

      it 'applies the default view when visiting the index page' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_current_path(/current_ct_page_view_id=/)
        expect(page).to have_css('.ct-page-view-button__name', text: 'My View')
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
        expect(page).not_to have_css('.cm-badge-green', text: 'PUBLISHED')
      end

      it 'shows visible columns in the Shown section of the modal' do
        visit '/cm_admin/demo_forms'
        open_manage_columns

        within('#columnActionModal .visible-columns-wrapper') do
          expect(page).to have_content('Id')
          expect(page).to have_content('Name')
        end
      end

      it 'shows hidden columns in the Hidden section of the modal' do
        visit '/cm_admin/demo_forms'
        open_manage_columns

        within('#columnActionModal .hidden-columns-wrapper') do
          expect(page).to have_content('Status')
          expect(page).to have_content('User')
        end
      end

      it 'reveals the Hidden section when hidden columns exist' do
        visit '/cm_admin/demo_forms'
        open_manage_columns

        within('#columnActionModal') do
          expect(page).not_to have_css('.hidden-columns-wrapper.hidden')
          expect(page).to have_content('Hidden')
        end
      end
    end

    context 'when all columns are visible in the view' do
      before do
        create_default_view(visible_columns: %w[id name status user_id], hidden_columns: [])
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
        open_manage_columns

        within('#columnActionModal') do
          expect(page).to have_css('.hidden-columns-wrapper.hidden', visible: :all)
        end
      end
    end

    context 'when column order is customized' do
      before do
        create_default_view(visible_columns: %w[name id status user_id], hidden_columns: [])
      end

      it 'renders columns in the saved order in the table' do
        visit '/cm_admin/demo_forms'

        headers = all('thead th').map(&:text).reject(&:blank?)
        expect(headers.index('NAME')).to be < headers.index('ID')
      end

      it 'renders columns in the saved order in the modal Shown section' do
        visit '/cm_admin/demo_forms'
        open_manage_columns

        within('#columnActionModal .visible-columns-list') do
          items = all('[data-section="cm-index-preference-item-name"]').map(&:text)
          expect(items.index('Name')).to be < items.index('Id')
        end
      end
    end
  end

  describe 'Applying Columns Without Saving' do
    it 'hides the column in the table without creating a saved view' do
      visit '/cm_admin/demo_forms'
      open_manage_columns

      within('#columnActionModal') do
        find("input[data-behaviour='manage-column-checkbox'][value='status']").click
        click_button 'Apply'
      end

      within('thead') do
        expect(page).not_to have_content('STATUS')
      end
      expect(CtPageView.where(owner: user)).to be_empty
    end
  end

  describe 'Saving a View' do
    it 'creates a CtPageView with the applied column configuration' do
      visit '/cm_admin/demo_forms'
      open_manage_columns

      within('#columnActionModal') do
        find("input[data-behaviour='manage-column-checkbox'][value='status']").click
        click_button 'Apply'
      end
      expect(page).not_to have_css('#columnActionModal', visible: true)

      open_modal('ctPageViewSaveModal', '.ct-page-view-button__primary')

      within('#ctPageViewSaveModal') do
        fill_in 'ct_page_view[name]', with: 'Without status'
        click_button 'Save'
      end

      expect(page).to have_css('.ct-page-view-button__name', text: 'Without status')

      ct_page_view = CtPageView.find_by(owner: user, ar_model_name: 'DemoForm')
      expect(ct_page_view).to be_present
      expect(ct_page_view.name).to eq('Without status')
      expect(ct_page_view.hidden_columns).to include('status')
      expect(ct_page_view.visible_columns).not_to include('status')
    end
  end

  describe 'User-specific Views' do
    before do
      create_default_view(visible_columns: %w[id name], hidden_columns: %w[status user_id])
    end

    it 'applies the view only to the owning user' do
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

    it 'does not show other users saved views' do
      login_as(other_user)
      visit '/cm_admin/demo_forms'

      expect(page).not_to have_css('.ct-page-view-button__name')
      expect(page).to have_css('.ct-page-view-button__primary', text: 'Save View')
    end
  end

  describe 'New Fields Handling' do
    context 'when the view does not include all current model columns' do
      before do
        create_default_view(visible_columns: %w[id name], hidden_columns: [])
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

    context 'when the view has stale column names not in the model' do
      before do
        create_default_view(visible_columns: %w[id name nonexistent_column], hidden_columns: %w[status])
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

  describe 'Per-page Logic' do
    context 'when the view has a custom per-page value' do
      before do
        create_default_view(visible_columns: %w[id name status user_id], records_per_page: 50)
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

    context 'with a view per-page of 10 and enough records' do
      before do
        create_default_view(visible_columns: %w[id name status user_id], records_per_page: 10)
        FactoryBot.create_list(:demo_form, 15, user: user)
      end

      it 'paginates records according to the view per-page' do
        visit '/cm_admin/demo_forms'

        expect(page).to have_content('10 / Page')
        expect(page).to have_content('Showing 1 to 10')
      end
    end
  end

  describe 'Clearing a View' do
    let!(:ct_page_view) do
      create_default_view(visible_columns: %w[id name], hidden_columns: %w[status user_id], records_per_page: 50)
    end

    it 'restores the default columns when the applied view is cleared' do
      visit '/cm_admin/demo_forms'

      within('thead') do
        expect(page).not_to have_content('STATUS')
      end

      find('.ct-page-view-button__clear').click

      expect(page).to have_current_path(/clear_ct_page_view=true/)
      expect(page).not_to have_css('.ct-page-view-button__name')
      within('thead') do
        expect(page).to have_content('ID')
        expect(page).to have_content('NAME')
        expect(page).to have_content('STATUS')
        expect(page).to have_content('USER')
      end
      expect(page).to have_content('20 / Page')
    end

    it 'keeps the saved view after clearing it' do
      visit '/cm_admin/demo_forms'
      find('.ct-page-view-button__clear').click

      expect(page).to have_current_path(/clear_ct_page_view=true/)
      expect(CtPageView.exists?(ct_page_view.id)).to be(true)
    end
  end

  describe 'Reset to Default Button' do
    it 'is hidden when no view is applied and no columns were changed' do
      visit '/cm_admin/demo_forms'
      open_manage_columns

      within('#columnActionModal .modal-footer') do
        expect(page).not_to have_button('Reset to default')
      end
    end

    it 'is shown when a saved view is applied' do
      create_default_view(visible_columns: %w[id name], hidden_columns: %w[status user_id])

      visit '/cm_admin/demo_forms'
      open_manage_columns

      within('#columnActionModal .modal-footer') do
        expect(page).to have_button('Reset to default')
      end
    end

    it 'restores the default columns after columns were applied without saving' do
      visit '/cm_admin/demo_forms'
      open_manage_columns

      within('#columnActionModal') do
        find("input[data-behaviour='manage-column-checkbox'][value='status']").click
        click_button 'Apply'
      end

      within('thead') do
        expect(page).not_to have_content('STATUS')
      end

      expect(page).not_to have_css('#columnActionModal', visible: true)

      open_manage_columns
      within('#columnActionModal') do
        click_button 'Reset to default'
      end

      expect(page).to have_current_path(/per_page=20/)
      expect(page).to have_css('thead th', text: 'STATUS')
    end
  end

  describe 'Default Column Visibility' do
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
      open_manage_columns

      within('#columnActionModal .visible-columns-list') do
        expect(page).to have_css('[data-section="cm-index-preference-item"]', minimum: 4)
      end
    end
  end
end
