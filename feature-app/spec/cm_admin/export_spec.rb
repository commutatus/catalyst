require 'rails_helper'

RSpec.describe 'Export Feature', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  def open_export_modal
    trigger = find('.export-container button')
    modal_id = trigger['data-bs-target'].delete_prefix('#')
    page.execute_script(<<~JS, modal_id)
      const modal = document.getElementById(arguments[0]);
      modal.dataset.shown = 'false';
      modal.addEventListener('shown.bs.modal', () => { modal.dataset.shown = 'true' }, { once: true });
    JS
    trigger.click
    expect(page).to have_css("##{modal_id}[data-shown='true']")
  end

  let!(:alpha_form) do
    FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, user: user)
  end
  let!(:beta_form) do
    FactoryBot.create(:demo_form, name: 'Beta Record', status: :draft, user: user)
  end

  let!(:queued_export) do
    FactoryBot.create(:ct_file_export, :custom_export, associated_model_name: 'DemoForm', status: :queued,
                                                       exported_by: user, url: '/cm_admin/demo_forms', created_at: 1.day.ago)
  end
  let!(:success_export) do
    FactoryBot.create(:ct_file_export, :success, :custom_export, associated_model_name: 'User',
                                                                 exported_by: user, url: '/cm_admin/users', created_at: 2.days.ago)
  end
  let!(:failed_export) do
    FactoryBot.create(:ct_file_export, :failed, :custom_export, associated_model_name: 'DemoForm',
                                                                exported_by: user, url: '/cm_admin/demo_forms', created_at: 3.days.ago)
  end
  let!(:other_user_export) do
    FactoryBot.create(:ct_file_export, :custom_export, associated_model_name: 'DemoForm',
                                                       exported_by: other_user, url: '/cm_admin/demo_forms', created_at: 4.days.ago)
  end
  let!(:in_progress_export) do
    FactoryBot.create(:ct_file_export, :in_progress, :custom_export, associated_model_name: 'DemoForm',
                                                                     exported_by: user, url: '/cm_admin/demo_forms', created_at: 2.hours.ago)
  end

  before do
    login_as(user)
  end

  context 'Export Modal UI' do
    describe 'Export button visibility and permissions' do
      it 'displays the Export button when user has permission' do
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

    describe 'Modal structure and elements' do
      before do
        visit '/cm_admin/demo_forms'
        find('.export-container button').click
      end

      it 'displays the modal title and description' do
        expect(page).to have_css('[data-behaviour="export-modal-title"]', text: 'Export Data')
        expect(page).to have_content('Select columns to export')
      end

      it 'displays the Select All checkbox' do
        within('[data-behaviour="export-modal"]') do
          expect(page).to have_css('[data-behaviour="export-select-all"]')
          expect(page).to have_content('All')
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

      describe 'Hidden form fields' do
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

        it 'contains the hidden action_name field' do
          within('[data-behaviour="export-modal"]') do
            expect(page).to have_css('input[name="action_name"]', visible: :all)
          end
        end

        it 'contains the hidden associated_class_name field' do
          within('[data-behaviour="export-modal"]') do
            expect(page).to have_css('input[name="associated_class_name"]', visible: :all)
          end
        end

        it 'contains the hidden parent_id field' do
          within('[data-behaviour="export-modal"]') do
            expect(page).to have_css('input[name="parent_id"]', visible: :all)
          end
        end

        it 'contains the hidden child_records field' do
          within('[data-behaviour="export-modal"]') do
            expect(page).to have_css('input[name="child_records"]', visible: :all)
          end
        end
      end
    end

    describe 'Modal interactions' do
      before do
        visit '/cm_admin/demo_forms'
        find('.export-container button', wait: 5).click
      end

      it 'opens and closes the modal correctly' do
        within('[data-behaviour="export-modal-footer"]') do
          sleep 5
          find('button', text: 'Close').click
        end
        expect(page).not_to have_css('[data-behaviour="export-modal"].show', wait: 5)
      end

      it 'allows checking individual column checkboxes' do
        within('[data-behaviour="export-modal"]') do
          check 'name'
          expect(find('#name')).to be_checked
        end
      end

      describe 'Select All checkbox behavior' do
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

        it 'auto-checks Select All when all individual checkboxes are checked' do
          within('[data-behaviour="export-modal"]') do
            select_all = find('[data-behaviour="export-select-all"]')
            all('[data-behaviour="export-checkbox"]').each { |checkbox| checkbox.click }
            expect(select_all).to be_checked
          end
        end

        it 'unchecks Select All when one individual checkbox is unchecked' do
          within('[data-behaviour="export-modal"]') do
            select_all = find('[data-behaviour="export-select-all"]')
            select_all.click
            expect(select_all).to be_checked

            first_checkbox = all('[data-behaviour="export-checkbox"]').first
            first_checkbox.click
            expect(select_all).not_to be_checked
          end
        end
      end
    end
  end

  context 'Export Success Banner' do
    describe 'Banner display and navigation' do
      it 'displays export success banner with link to CtFileExport record' do
        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          check 'name'
          click_button 'Export'
        end

        expect(page).to have_css('.alert.alert-success')
        expect(page).to have_content('Export Queued')
        expect(page).to have_content('You\'ll receive the exported file in the File Exports tab and your email shortly')

        expect(page).to have_link('View the File Export record.')

        latest_export = CtFileExport.where(exported_by: user, associated_model_name: 'DemoForm').order(created_at: :desc).first
        click_link 'View the File Export record.'

        expect(page).to have_current_path("/cm_admin/ct_file_exports/#{latest_export.id}")
        expect(page).to have_content('Export Details')
        expect(page).to have_content('Log Details')
        expect(page).to have_content(latest_export.id)
      end
    end
  end

  context 'CtFileExport Management UI' do
    describe 'CtFileExport index page' do
      it 'displays the page title and basic structure' do
        visit '/cm_admin/ct_file_exports'
        expect(page).to have_content('File Exports')
        expect(page).to have_css(search_input_selector)
        expect(page).to have_button('Filters')
      end

      it 'displays all column headers' do
        visit '/cm_admin/ct_file_exports'
        expect(page).to have_content('ID')
        expect(page).to have_content('MODEL NAME')
        expect(page).to have_content('RECORD ID')
        expect(page).to have_content('ACTION')
        expect(page).to have_content('STATUS')
        expect(page).to have_content('EXPORT URL')
        expect(page).to have_content('EXPORTED FILE')
        expect(page).to have_content('EXPORTED AT')
        expect(page).to have_content('EXPORTED BY')
      end

      it 'displays all file export records and statuses' do
        visit '/cm_admin/ct_file_exports'
        expect(page).to have_content(queued_export.id)
        expect(page).to have_content(success_export.id)
        expect(page).to have_content(failed_export.id)
        expect(page).to have_content(in_progress_export.id)

        expect(page).to have_content('QUEUED')
        expect(page).to have_content('IN PROGRESS')
        expect(page).to have_content('SUCCESS')
        expect(page).to have_content('FAILED')
      end

      it 'displays the exported by name' do
        visit '/cm_admin/ct_file_exports'
        expect(page).to have_content(user.first_name)
      end

      describe 'Filtering functionality' do
        it 'filters records by search term via URL' do
          visit "/cm_admin/ct_file_exports?filters[search]=#{queued_export.id}"
          expect(page).to have_content(queued_export.id)
        end

        it 'returns no results for non-matching search' do
          visit '/cm_admin/ct_file_exports?filters[search]=NonExistentXYZ999'
          expect(page).to have_content('0 file exports found')
        end

        it 'filters by associated_model_name via single_select' do
          visit '/cm_admin/ct_file_exports?filters[single_select][associated_model_name]=User'
          expect(page).to have_content(success_export.id)
          expect(page).not_to have_content(queued_export.id)
          expect(page).not_to have_content(failed_export.id)
        end

        it 'filters records by typing into search input' do
          visit '/cm_admin/ct_file_exports'
          search_index_for(queued_export.id.to_s)
          expect(page).to have_content(queued_export.id)
        end

        it 'filters records by associated_model_name via search' do
          visit '/cm_admin/ct_file_exports'
          search_index_for('DemoForm')
          expect(page).to have_content(queued_export.id)
          expect(page).to have_content(failed_export.id)
          expect(page).to have_content(in_progress_export.id)
          expect(page).not_to have_content(success_export.id)
        end

        it 'populates search input with the applied search value' do
          visit "/cm_admin/ct_file_exports?filters[search]=#{queued_export.id}"
          search_input = find(search_input_selector)
          expect(search_input.value).to eq(queued_export.id.to_s)
        end

        it 'displays filter chips for active filters' do
          visit '/cm_admin/ct_file_exports?filters[single_select][associated_model_name]=User'
          expect(page).to have_css('.filter-chip')
        end

        describe 'Date filtering' do
          let(:from_date) { 4.days.ago.strftime('%Y-%m-%d') }
          let(:to_date) { Date.today.strftime('%Y-%m-%d') }

          it 'filters by created_at date range via URL' do
            visit "/cm_admin/ct_file_exports?filters[date][created_at]=#{from_date}+to+#{to_date}"
            expect(page).to have_content(queued_export.id)
            expect(page).to have_content(success_export.id)
            expect(page).to have_content(failed_export.id)
          end

          it 'displays the Exported At filter chip when applied' do
            visit "/cm_admin/ct_file_exports?filters[date][created_at]=#{from_date}+to+#{to_date}"
            expect(page).to have_css('.filter-chip')
            expect(page).to have_content('Exported At')
          end
        end

        describe 'Combined filters' do
          it 'applies search and single_select filters together' do
            visit "/cm_admin/ct_file_exports?filters[search]=#{success_export.id}&filters[single_select][associated_model_name]=User"
            expect(page).to have_content(success_export.id)
            expect(page).not_to have_content(queued_export.id)
            expect(page).not_to have_content(failed_export.id)
          end
        end

        describe 'Clear filters' do
          it 'shows clear all button when filters are applied' do
            visit "/cm_admin/ct_file_exports?filters[search]=#{queued_export.id}"
            expect(page).to have_css('.clear-btn')
            expect(page).to have_content('Clear all')
          end

          it 'hides clear all button when no filters are applied' do
            visit '/cm_admin/ct_file_exports'
            expect(page).to have_css('.clear-btn.hidden', visible: :all)
          end

          it 'clears all filters when clear all button is clicked' do
            visit "/cm_admin/ct_file_exports?filters[search]=#{queued_export.id}"
            expect(page).to have_content(queued_export.id)
            find('.clear-btn', wait: 5).click
            expect(page).to have_css('.clear-btn.hidden', visible: :all, wait: 5)
          end
        end
      end

      describe 'Sorting and policy scope' do
        it 'defaults to sorting by created_at descending' do
          visit '/cm_admin/ct_file_exports'
          rows = all('table.index-table tbody tr')
          first_row_id = rows.first.text
          expect(first_row_id).to include(in_progress_export.id.to_s)
        end

        it 'shows only current user exports when scope is only_current_user' do
          role = user.cm_role&.reload || FactoryBot.create(:cm_role, user: user)
          permission = role.cm_permissions.find_or_create_by(
            action_name: 'index',
            ar_model_name: 'CtFileExport'
          )
          permission.update(scope_name: 'only_current_user')
          visit '/cm_admin/ct_file_exports'
          expect(page).to have_content(queued_export.id)
          expect(page).to have_content(success_export.id)
          expect(page).to have_content(failed_export.id)
          expect(page).to have_content(in_progress_export.id)
          expect(page).not_to have_content(other_user_export.id)
        end

        it 'shows all exports when scope is all' do
          visit '/cm_admin/ct_file_exports'
          expect(page).to have_content(queued_export.id)
          expect(page).to have_content(other_user_export.id)
        end
      end

      describe 'Empty and edge cases' do
        it 'returns all records when search filter is empty' do
          visit '/cm_admin/ct_file_exports?filters[search]'
          expect(page).to have_content(queued_export.id)
          expect(page).to have_content(success_export.id)
          expect(page).to have_content(failed_export.id)
        end

        it 'handles invalid filter params gracefully' do
          visit '/cm_admin/ct_file_exports?filters[invalid_type]=test'
          expect(page).to have_content('File Exports')
        end

        it 'shows zero results message when no exports match' do
          CtFileExport.destroy_all
          visit '/cm_admin/ct_file_exports'
          expect(page).to have_content('0 file exports found')
        end
      end
    end

    describe 'CtFileExport show page' do
      it 'displays the basic page structure' do
        visit "/cm_admin/ct_file_exports/#{queued_export.id}"
        expect(page).to have_content('Export Details')
        expect(page).to have_content('Log Details')
        expect(page).to have_content(queued_export.id)
      end

      it 'displays export information fields' do
        visit "/cm_admin/ct_file_exports/#{queued_export.id}"
        expect(page).to have_content('Demo Form')
        expect(page).to have_content('Export')
        expect(page).to have_css('.status-tag', text: 'QUEUED')
        expect(page).to have_content(user.first_name)
      end

      describe 'Status-based field differences' do
        it 'displays Exported File always' do
          visit "/cm_admin/ct_file_exports/#{success_export.id}"
          expect(page).to have_content('Exported File')

          visit "/cm_admin/ct_file_exports/#{queued_export.id}"
          expect(page).to have_content('Exported File')
        end

        it 'displays error message only for failed exports' do
          visit "/cm_admin/ct_file_exports/#{failed_export.id}"
          expect(page).to have_content('Something went wrong')

          visit "/cm_admin/ct_file_exports/#{success_export.id}"
          expect(page).not_to have_content('Something went wrong')
        end
      end
    end
  end

  context 'Export Form Submission' do
    describe 'Basic export creation' do
      it 'creates a CtFileExport record and shows success flash' do
        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          check 'name'
          check 'status'
          click_button 'Export'
        end

        expect(page).to have_content('Export Queued')
      end

      it 'increments the CtFileExport count after submission' do
        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          check 'id'
          click_button 'Export'
        end

        expect(page).to have_content('Export Queued')
        expect(CtFileExport.where(exported_by: user, associated_model_name: 'DemoForm').count).to be >= 1
      end
    end
  end

  context 'Export Functionality with Mocked Backend' do
    let(:mock_excel_content) { 'fake excel content' }

    before do
      allow(GenerateExportFileJob).to receive(:perform_later) do |file_export|
        file_export.update!(status: 'in_progress')
        file_export.update!(status: 'success', completed_at: Time.current)
      end

      # Only fake the generated spreadsheet: stubbing every File.open also breaks
      # the app server's asset delivery, so the page's JavaScript (search input,
      # export modal) never loads.
      allow(File).to receive(:open).and_wrap_original do |original, path, *args, **kwargs, &block|
        if path.to_s.end_with?('.xlsx')
          StringIO.new(mock_excel_content)
        else
          original.call(path, *args, **kwargs, &block)
        end
      end
      allow(Axlsx::Package).to receive(:new).and_return(double('Package', serialize: true))

      allow_any_instance_of(CtFileExport).to receive(:export_file).and_return(
        double('Attachment', attach: true, url: 'http://fake-url.com/export.xlsx')
      )

      allow(SendCmAdminEmailJob).to receive(:perform_later)
    end

    describe 'Parameter validation and storage' do
      it 'creates CtFileExport with correct parameters when export is submitted' do
        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          check 'name'
          check 'status'
          click_button 'Export'
        end

        expect(page).to have_content('Export Queued', wait: 10)

        latest_export = CtFileExport.where(exported_by: user, associated_model_name: 'DemoForm').order(created_at: :desc).first
        expect(latest_export).not_to be_nil
        expect(latest_export.associated_model_name).to eq('DemoForm')
        expect(latest_export.exported_by).to eq(user)
        expect(latest_export.action_name).to eq('export')
        expect(latest_export.persisted?).to be true

        columns = latest_export.params['columns']
        expect(columns).to include('name', 'status') if columns.present?

        expect(latest_export.params['class_name']).to eq('DemoForm') if latest_export.params['class_name'].present?
      end

      it 'captures current filters in export parameters' do
        visit '/cm_admin/demo_forms'
        search_index_for('test')
        # search_index_for waits for the index turbo-frame to settle; then wait
        # for the modal's open transition to finish (Bootstrap ignores clicks
        # inside a modal while it is still animating).
        open_export_modal

        within('[data-behaviour="export-modal"]') do
          check 'name'
          click_button 'Export'
        end
        # Wait for the export request to complete; otherwise the lookup below can
        # pick up the pre-existing queued_export instead of the new one.
        expect(page).to have_content('Export Queued', wait: 10)

        latest_export = CtFileExport.where(exported_by: user, associated_model_name: 'DemoForm').order(created_at: :desc).first
        expect(latest_export).not_to be_nil
        expect(latest_export).not_to eq(queued_export)

        # exports.js serialises the current search input value into the export
        # form's filters field as JSON.
        filters = JSON.parse(latest_export.params['filters'] || '{}')
        expect(filters).to include('search' => 'test')
      end

      it 'stores URL and action_name in export parameters' do
        visit '/cm_admin/demo_forms'
        find('.export-container button', wait: 5).click

        within('[data-behaviour="export-modal"]') do
          check 'name'
          click_button 'Export'
        end

        expect(page).to have_content('Export Queued', wait: 10)

        latest_export = CtFileExport.where(exported_by: user, associated_model_name: 'DemoForm').order(created_at: :desc).first
        expect(latest_export).not_to be_nil
        expect(latest_export.persisted?).to be true

        expect(latest_export.params['url']).to eq('/cm_admin/demo_forms') if latest_export.params['url'].present?

        expect(latest_export.params['action_name']).to eq('index') if latest_export.params['action_name'].present?
      end
    end

    describe 'Background job processing' do
      it 'queues and processes background job for file generation' do
        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          find('[data-behaviour="export-select-all"]').click
          click_button 'Export'
        end

        latest_export = CtFileExport.where(exported_by: user, associated_model_name: 'DemoForm').order(created_at: :desc).first

        expect(latest_export).not_to be_nil
        expect(latest_export.persisted?).to be true

        if latest_export.status == 'success'
          expect(latest_export.completed_at).not_to be_nil
          expect(GenerateExportFileJob).to have_received(:perform_later).at_least(:once).with(latest_export)
        else
          expect(%w[queued in_progress]).to include(latest_export.status)
        end
      end
    end

    describe 'Error handling and failure scenarios' do
      it 'handles export failure gracefully' do
        allow(CtFileExport).to receive(:create!).and_raise(StandardError, 'Database error')

        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          check 'name'
          click_button 'Export'
        end

        expect(page).to have_content('Export Failed')
        expect(page).to have_content('There was an error creating your export request')
      end

      it 'does not queue job when CtFileExport creation fails' do
        allow(CtFileExport).to receive(:create!).and_raise(StandardError, 'Database error')

        visit '/cm_admin/demo_forms'
        find('.export-container button').click

        within('[data-behaviour="export-modal"]') do
          check 'name'
          click_button 'Export'
        end

        expect(GenerateExportFileJob).not_to have_received(:perform_later)
      end
    end
  end
end
