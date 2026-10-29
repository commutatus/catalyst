require "rails_helper"

RSpec.describe "Page Views - UI", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) do
    FactoryBot.create(:demo_form, name: "Alpha Record", status: :published, user: user)
  end

  before do
    login_as(user)
  end

  def toggle_manage_column(column_name)
    find("input[data-behaviour='manage-column-checkbox'][value='#{column_name}']").click
  end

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
    open_modal("columnActionModal", ".column-btn")
  end

  def create_default_view(**attributes)
    CtPageView.create!(
      owner: user,
      name: "My View",
      ar_model_name: "DemoForm",
      associated_ar_model_name: "",
      is_default: true,
      **attributes
    )
  end

  describe "Manage Columns Modal Elements" do
    before do
      visit "/cm_admin/demo_forms"
      open_manage_columns
    end

    it "displays the column management button on the index page" do
      visit "/cm_admin/demo_forms"

      expect(page).to have_css(".column-btn")
    end

    it "opens the manage columns modal when button is clicked" do
      expect(page).to have_css("#columnActionModal", visible: true)
    end

    it "displays Manage Columns title in the modal header" do
      within("#columnActionModal") do
        expect(page).to have_css(".modal-title", text: "Manage Columns")
      end
    end

    it "displays close button in the modal header" do
      within("#columnActionModal .modal-header") do
        expect(page).to have_css(".btn-close")
      end
    end

    it "displays Apply button in the modal footer" do
      within("#columnActionModal .modal-footer") do
        expect(page).to have_button("Apply")
      end
    end

    it "displays search input for columns" do
      within("#columnActionModal") do
        expect(page).to have_css("#manage-column-search")
      end
    end

    it "displays Shown heading for visible columns section" do
      within("#columnActionModal .visible-columns-wrapper") do
        expect(page).to have_content("Shown")
      end
    end

    it "displays all column names in the Shown section" do
      within("#columnActionModal .visible-columns-wrapper") do
        expect(page).to have_content("Id")
        expect(page).to have_content("Name")
        expect(page).to have_content("Status")
        expect(page).to have_content("User")
      end
    end

    it "hides the Hidden section when no columns are hidden" do
      within("#columnActionModal") do
        expect(page).to have_css(".hidden-columns-wrapper.hidden", visible: :all)
      end
    end

    it "stores the view state key on the modal" do
      expect(page).to have_css("#columnActionModal[data-storage-key]", visible: :all)
    end
  end

  describe "Column Interactions" do
    it "closes the modal after applying columns" do
      visit "/cm_admin/demo_forms"
      open_manage_columns

      within("#columnActionModal") do
        toggle_manage_column("status")
        click_button "Apply"
      end

      expect(page).not_to have_css("#columnActionModal", visible: true)
    end

    it "hides the column in the table after applying" do
      visit "/cm_admin/demo_forms"
      open_manage_columns

      within("#columnActionModal") do
        toggle_manage_column("status")
        click_button "Apply"
      end

      within("thead") do
        expect(page).to have_content("ID")
        expect(page).to have_content("NAME")
        expect(page).not_to have_content("STATUS")
      end
    end
  end

  describe "Per-page Dropdown" do
    it "displays per-page dropdown with default value" do
      visit "/cm_admin/demo_forms"

      expect(page).to have_css('[data-section="per-page-dropdown"]')
      expect(page).to have_content("20 / Page")
    end

    it "displays all per-page options in the dropdown" do
      visit "/cm_admin/demo_forms"

      find('[data-section="per-page-dropdown"]').click

      [10, 20, 50, 100].each do |per_page|
        expect(page).to have_css("[data-behaviour='cm-per-page'][data-per-page='#{per_page}']")
      end
    end

    it "highlights the default per-page option as active" do
      visit "/cm_admin/demo_forms"

      find('[data-section="per-page-dropdown"]').click

      expect(page).to have_css('[data-behaviour="cm-per-page"].active', text: "20")
    end
  end

  describe "First Column Behavior in Modal" do
    before do
      visit "/cm_admin/demo_forms"
      open_manage_columns
    end

    it "marks the first column item as disabled" do
      within("#columnActionModal .visible-columns-list") do
        first_item = all('[data-section="cm-index-preference-item"]').first
        expect(first_item[:class]).to include("disabled-item")
      end
    end

    it "uses fixed dragger for the first column" do
      within("#columnActionModal .visible-columns-list") do
        first_item = all('[data-section="cm-index-preference-item"]').first
        within(first_item) do
          expect(page).to have_css(".fixed.dragger-bar")
        end
      end
    end

    it "uses draggable dragger for non-first columns" do
      within("#columnActionModal .visible-columns-list") do
        items = all('[data-section="cm-index-preference-item"]')
        within(items[1]) do
          expect(page).to have_css(".dragger.dragger-bar")
        end
      end
    end

    it "does not add pointer class on the id column toggle" do
      within("#columnActionModal .visible-columns-list") do
        first_item = all('[data-section="cm-index-preference-item"]').first
        within(first_item) do
          manage_checkbox = find('input[data-behaviour="manage-column-checkbox"]', visible: :all)
          expect(manage_checkbox[:class]).not_to include("pointer")
        end
      end
    end

    it "adds pointer class on non-id column toggles" do
      within("#columnActionModal .visible-columns-list") do
        items = all('[data-section="cm-index-preference-item"]')
        within(items[1]) do
          manage_checkbox = find('input[data-behaviour="manage-column-checkbox"]', visible: :all)
          expect(manage_checkbox[:class]).to include("pointer")
        end
      end
    end
  end

  describe "JavaScript Interactions - Column Search" do
    before do
      visit "/cm_admin/demo_forms"
      open_manage_columns
    end

    it "filters column items by search text" do
      within("#columnActionModal") do
        fill_in "manage-column-search", with: "Name"

        visible_items = all('[data-section="cm-index-preference-item"]', visible: true)
        visible_names = visible_items.map { |item| item.find('[data-section="cm-index-preference-item-name"]').text }
        expect(visible_names).to include("Name")
      end
    end

    it "hides non-matching column items" do
      within("#columnActionModal") do
        fill_in "manage-column-search", with: "Name"

        hidden_items = all('[data-section="cm-index-preference-item"]', visible: false)
        expect(hidden_items.size).to be > 0
      end
    end

    it "shows all items when search is cleared" do
      within("#columnActionModal") do
        search_input = find("#manage-column-search")
        search_input.set("Name")
        search_input.set("")

        total_items = all('[data-section="cm-index-preference-item"]', visible: :all).size
        visible_items = all('[data-section="cm-index-preference-item"]', visible: true)
        expect(visible_items.size).to eq(total_items)
      end
    end
  end

  describe "JavaScript Interactions - Column Toggling" do
    it "moves column to Hidden section when toggled off" do
      visit "/cm_admin/demo_forms"
      open_manage_columns

      within("#columnActionModal") do
        toggle_manage_column("status")

        within(".hidden-columns-wrapper") do
          expect(page).to have_content("Status")
        end
      end
    end

    it "reveals Hidden section when first column is toggled off" do
      visit "/cm_admin/demo_forms"
      open_manage_columns

      within("#columnActionModal") do
        expect(page).to have_css(".hidden-columns-wrapper.hidden", visible: :all)

        toggle_manage_column("status")

        expect(page).not_to have_css(".hidden-columns-wrapper.hidden")
      end
    end

    it "moves column back to Shown section when toggled on" do
      create_default_view(visible_columns: %w[id name user_id], hidden_columns: %w[status])

      visit "/cm_admin/demo_forms"
      open_manage_columns

      within("#columnActionModal") do
        expect(page).to have_css(".hidden-columns-wrapper", text: "Status")
        toggle_manage_column("status")
      end

      within("#columnActionModal .visible-columns-wrapper") do
        expect(page).to have_content("Status")
      end
    end

    it "hides Hidden section when last hidden column is toggled on" do
      create_default_view(visible_columns: %w[id name user_id], hidden_columns: %w[status])

      visit "/cm_admin/demo_forms"
      open_manage_columns

      within("#columnActionModal") do
        expect(page).not_to have_css(".hidden-columns-wrapper.hidden")

        toggle_manage_column("status")

        expect(page).to have_css(".hidden-columns-wrapper.hidden", visible: :all)
      end
    end
  end

  describe "Saved Views Controls" do
    it "displays the Save View button when the user has no saved views" do
      visit "/cm_admin/demo_forms"

      expect(page).to have_css(".ct-page-view-button__primary", text: "Save View")
    end

    it "displays the applied view name with a clear control" do
      create_default_view(visible_columns: %w[id name status user_id])

      visit "/cm_admin/demo_forms"

      expect(page).to have_css(".ct-page-view-button__name", text: "My View")
      expect(page).to have_css(".ct-page-view-button__clear")
    end

    it "includes the view state key on the per-page dropdown" do
      visit "/cm_admin/demo_forms"

      expect(page).to have_css('.pagination-bar [data-controller="index-preference"][data-storage-key]')
    end
  end
end
