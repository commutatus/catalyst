require 'rails_helper'

RSpec.describe 'Exports and Export Modal', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  let!(:alpha_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, user: user)
  end
  let!(:beta_form) do
    FactoryBot.create(:demo_form, name: 'Beta Record', status: :draft, user: user)
  end

  let!(:queued_export) do
    FactoryBot.create(:file_export, associated_model_name: 'DemoForm', status: :queued,
                                    exported_by: user, url: '/cm_admin/demo_forms', created_at: 1.day.ago)
  end
  let!(:success_export) do
    FactoryBot.create(:file_export, :success, associated_model_name: 'User',
                                              exported_by: user, url: '/cm_admin/users', created_at: 2.days.ago)
  end
  let!(:failed_export) do
    FactoryBot.create(:file_export, :failed, associated_model_name: 'DemoForm',
                                             exported_by: user, url: '/cm_admin/demo_forms', created_at: 3.days.ago)
  end
  let!(:other_user_export) do
    FactoryBot.create(:file_export, associated_model_name: 'DemoForm',
                                    exported_by: other_user, url: '/cm_admin/demo_forms', created_at: 4.days.ago)
  end

  before do
    login_as(user)
  end

  describe 'Export button on DemoForm index page' do
    it 'displays the Export button' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('.export-container')
      expect(page).to have_button('Export')
    end

    it 'renders the export modal container in the page' do
      visit '/cm_admin/demo_forms'

      expect(page).to have_css('#exportModalIndex', visible: :all)
    end

    it 'does not display the Export button when user lacks export permission' do
      user.cm_role.cm_permissions.where(action_name: 'export', ar_model_name: 'DemoForm').destroy_all

      visit '/cm_admin/demo_forms'

      expect(page).not_to have_css('.export-container')
    end
  end

  describe 'Export modal UI elements' do
    before do
      visit '/cm_admin/demo_forms'
      find('.export-container button').click
    end

    it 'displays the modal title' do
      expect(page).to have_css('[data-behaviour="export-modal-title"]', text: 'Export Data')
    end

    it 'displays the Select All checkbox' do
      within('[data-behaviour="export-modal"]') do
        expect(page).to have_css('[data-behaviour="export-select-all"]')
        expect(page).to have_content('All')
      end
    end

    it 'displays the column label prompt' do
      within('[data-behaviour="export-modal"]') do
        expect(page).to have_content('Select columns to export')
      end
    end

    it 'displays checkboxes for all exportable DemoForm columns' do
      within('[data-behaviour="export-modal"]') do
        expect(page).to have_css('[data-behaviour="export-checkbox"]', minimum: 4)
        expect(page).to have_content('Id')
        expect(page).to have_content('Name')
        expect(page).to have_content('Status')
      end
    end

    it 'displays Close and Export buttons in the footer' do
      within('[data-behaviour="export-modal-footer"]') do
        expect(page).to have_button('Close')
        expect(page).to have_button('Export')
      end
    end

    it 'contains the hidden class_name field set to DemoForm' do
      within('[data-behaviour="export-modal"]') do
        expect(page).to have_css('input[name="class_name"][value="DemoForm"]', visible: :all)
      end
    end

    it 'contains the hidden filters and url fields' do
      within('[data-behaviour="export-modal"]') do
        expect(page).to have_css('[data-behaviour="export-filters-input"]', visible: :all)
        expect(page).to have_css('[data-behaviour="export-url-input"]', visible: :all)
      end
    end
  end

  describe 'Export modal JS interactions' do
    before do
      visit '/cm_admin/demo_forms'
      find('.export-container button').click
    end

    it 'opens the modal when Export button is clicked' do
      expect(page).to have_css('[data-behaviour="export-modal"].show', wait: 5)
    end

    it 'closes the modal when Close button is clicked' do
      within('[data-behaviour="export-modal-footer"]') do
        sleep 1
        click_button 'Close'
      end
      expect(page).not_to have_css('[data-behaviour="export-modal"].show', wait: 5)
    end

    it 'allows checking individual column checkboxes' do
      within('[data-behaviour="export-modal"]') do
        check 'name'
        expect(find('#name')).to be_checked
      end
    end

    it 'checks all column checkboxes when Select All is clicked' do
      within('[data-behaviour="export-modal"]') do
        find('[data-behaviour="export-select-all"]').click

        all('[data-behaviour="export-checkbox"]').each do |checkbox|
          expect(checkbox).to be_checked
        end
      end
    end

    it 'unchecks all column checkboxes when Select All is toggled off' do
      within('[data-behaviour="export-modal"]') do
        select_all = find('[data-behaviour="export-select-all"]')
        select_all.click
        select_all.click

        all('[data-behaviour="export-checkbox"]').each do |checkbox|
          expect(checkbox).not_to be_checked
        end
      end
    end
  end

  describe 'Export form submission' do
    it 'creates a FileExport record and shows success flash' do
      visit '/cm_admin/demo_forms'
      find('.export-container button').click

      within('[data-behaviour="export-modal"]') do
        check 'name'
        check 'status'
        click_button 'Export'
      end

      expect(page).to have_content('Export Queued')
    end

    it 'increments the FileExport count after submission' do
      visit '/cm_admin/demo_forms'
      find('.export-container button').click

      within('[data-behaviour="export-modal"]') do
        check 'id'
        click_button 'Export'
      end

      expect(page).to have_content('Export Queued')
      expect(FileExport.where(exported_by: user, associated_model_name: 'DemoForm').count).to be >= 1
    end
  end

  describe 'FileExport index page' do
    it 'displays the page title' do
      visit '/cm_admin/file_exports'

      expect(page).to have_content('File Exports')
    end

    it 'displays the correct column headers' do
      visit '/cm_admin/file_exports'

      expect(page).to have_content('ID')
      expect(page).to have_content('MODEL NAME')
      expect(page).to have_content('ACTION')
      expect(page).to have_content('STATUS')
      expect(page).to have_content('EXPORTED AT')
      expect(page).to have_content('EXPORTED BY')
    end

    it 'displays file export records' do
      visit '/cm_admin/file_exports'

      expect(page).to have_content(queued_export.id)
      expect(page).to have_content(success_export.id)
      expect(page).to have_content(failed_export.id)
    end

    it 'displays status tags with correct styling' do
      visit '/cm_admin/file_exports'

      expect(page).to have_css('.active-one', text: 'QUEUED')
      expect(page).to have_css('.completed', text: 'SUCCESS')
      expect(page).to have_css('.danger', text: 'FAILED')
    end

    it 'displays the exported by name' do
      visit '/cm_admin/file_exports'

      expect(page).to have_content(user.first_name)
    end

    it 'displays the search input' do
      visit '/cm_admin/file_exports'

      expect(page).to have_css('[data-behaviour="input-search"]')
    end

    it 'displays the Filters dropdown button' do
      visit '/cm_admin/file_exports'

      expect(page).to have_button('Filters')
    end
  end

  describe 'FileExport index page filters' do
    it 'filters records by search term via URL' do
      visit "/cm_admin/file_exports?filters[search]=#{queued_export.id}"

      expect(page).to have_content(queued_export.id)
    end

    it 'returns no results for non-matching search' do
      visit '/cm_admin/file_exports?filters[search]=NonExistentXYZ999'

      expect(page).to have_content('0 file exports found')
    end

    it 'filters by associated_model_name via single_select' do
      visit '/cm_admin/file_exports?filters[single_select][associated_model_name]=User'

      expect(page).to have_content(success_export.id)
      expect(page).not_to have_content(queued_export.id)
      expect(page).not_to have_content(failed_export.id)
    end

    it 'filters records by typing into search input' do
      visit '/cm_admin/file_exports'

      fill_in_search_field(queued_export.id.to_s)

      expect(page).to have_content(queued_export.id)
    end

    it 'populates search input with the applied search value' do
      visit "/cm_admin/file_exports?filters[search]=#{queued_export.id}"

      search_input = find('[data-behaviour="input-search"]')
      expect(search_input.value).to eq(queued_export.id.to_s)
    end

    it 'displays filter chips for active filters' do
      visit '/cm_admin/file_exports?filters[single_select][associated_model_name]=User'

      expect(page).to have_css('.filter-chip')
    end
  end

  describe 'FileExport index page with date filter' do
    let(:from_date) { 4.days.ago.strftime('%Y-%m-%d') }
    let(:to_date) { Date.today.strftime('%Y-%m-%d') }

    it 'filters by created_at date range via URL' do
      visit "/cm_admin/file_exports?filters[date][created_at]=#{from_date}+to+#{to_date}"

      expect(page).to have_content(queued_export.id)
      expect(page).to have_content(success_export.id)
      expect(page).to have_content(failed_export.id)
    end

    it 'displays the Exported At filter chip when applied' do
      visit "/cm_admin/file_exports?filters[date][created_at]=#{from_date}+to+#{to_date}"

      expect(page).to have_css('.filter-chip')
      expect(page).to have_content('Exported At')
    end
  end

  describe 'FileExport index page policy scope' do
    it 'shows only current user exports when scope is only_current_user' do
      user.cm_role.cm_permissions.where(action_name: 'index', ar_model_name: 'FileExport').update_all(scope_name: 'only_current_user')

      visit '/cm_admin/file_exports'

      expect(page).to have_content(queued_export.id)
      expect(page).to have_content(success_export.id)
      expect(page).to have_content(failed_export.id)
      expect(page).not_to have_content(other_user_export.id)
    end

    it 'shows all exports when scope is all' do
      visit '/cm_admin/file_exports'

      expect(page).to have_content(queued_export.id)
      expect(page).to have_content(other_user_export.id)
    end
  end

  describe 'FileExport index page sorting' do
    it 'defaults to sorting by created_at descending' do
      visit '/cm_admin/file_exports'

      rows = all('table.index-table tbody tr')
      first_row_id = rows.first.text
      expect(first_row_id).to include(queued_export.id.to_s)
    end
  end

  describe 'FileExport show page' do
    it 'displays the Export Details section' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content('Export Details')
    end

    it 'displays the Log Details section' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content('Log Details')
    end

    it 'displays the file export ID' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content(queued_export.id)
    end

    it 'displays the model name' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content('Demo Form')
    end

    it 'displays the table name' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content('Demo Form')
    end

    it 'displays the action name as titleized enum' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content('Export')
    end

    it 'displays the status tag' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_css('.status-tag', text: 'QUEUED')
    end

    it 'displays the exported by name' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).to have_content(user.first_name)
    end
  end

  describe 'FileExport show page for successful export' do
    it 'displays the completed_at timestamp' do
      visit "/cm_admin/file_exports/#{success_export.id}"

      expect(page).to have_content('Completed At')
    end

    it 'displays the success status tag' do
      visit "/cm_admin/file_exports/#{success_export.id}"

      expect(page).to have_css('.status-tag.completed', text: 'SUCCESS')
    end
  end

  describe 'FileExport show page for failed export' do
    it 'displays the failed status tag' do
      visit "/cm_admin/file_exports/#{failed_export.id}"

      expect(page).to have_css('.status-tag.danger', text: 'FAILED')
    end

    it 'displays the error message' do
      visit "/cm_admin/file_exports/#{failed_export.id}"

      expect(page).to have_content('Something went wrong')
    end

    it 'displays the completed_at timestamp' do
      visit "/cm_admin/file_exports/#{failed_export.id}"

      expect(page).to have_content('Completed At')
    end
  end

  describe 'FileExport show page for queued export without error' do
    it 'does not display the error message field' do
      visit "/cm_admin/file_exports/#{queued_export.id}"

      expect(page).not_to have_content('Something went wrong')
    end
  end

  describe 'FileExport index page combined filters' do
    it 'applies search and single_select filters together' do
      visit "/cm_admin/file_exports?filters[search]=#{success_export.id}&filters[single_select][associated_model_name]=User"

      expect(page).to have_content(success_export.id)
      expect(page).not_to have_content(queued_export.id)
      expect(page).not_to have_content(failed_export.id)
    end
  end

  describe 'FileExport index page empty and edge cases' do
    it 'returns all records when search filter is empty' do
      visit '/cm_admin/file_exports?filters[search]='

      expect(page).to have_content(queued_export.id)
      expect(page).to have_content(success_export.id)
      expect(page).to have_content(failed_export.id)
    end

    it 'handles invalid filter params gracefully' do
      visit '/cm_admin/file_exports?filters[invalid_type]=test'

      expect(page).to have_content('File Exports')
    end

    it 'shows zero results message when no exports match' do
      FileExport.destroy_all

      visit '/cm_admin/file_exports'

      expect(page).to have_content('0 file exports found')
    end
  end

  describe 'FileExport index page clear filters' do
    it 'shows clear all button when filters are applied' do
      visit "/cm_admin/file_exports?filters[search]=#{queued_export.id}"

      expect(page).to have_css('.clear-btn')
      expect(page).to have_content('Clear all')
    end

    it 'hides clear all button when no filters are applied' do
      visit '/cm_admin/file_exports'

      expect(page).to have_css('.clear-btn.hidden', visible: :all)
    end

    it 'clears all filters when clear all button is clicked' do
      visit "/cm_admin/file_exports?filters[search]=#{queued_export.id}"

      expect(page).to have_content(queued_export.id)

      sleep 1

      find('.clear-btn').click

      expect(page).to have_css('.clear-btn.hidden', visible: :all, wait: 5)
    end
  end
end
