require "rails_helper"

RSpec.describe "Row Actions - Lazy Load", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user, first_name: "John", last_name: "Doe") }

  before do
    login_as(user)
  end

  let!(:draft_form) do
    FactoryBot.create(:demo_form, name: "Draft Record", age: 25, user: user)
  end

  context "page load without dropdown interaction" do
    it "does not render action items inline for row action dropdowns" do
      visit "/cm_admin/demo_forms"

      menu = find(".table-action-dropdown", match: :first, visible: false)
      expect(menu).not_to have_selector(".popup-option", visible: false)
    end

    it "renders a loading skeleton in the dropdown" do
      visit "/cm_admin/demo_forms"

      menu = find(".table-action-dropdown", match: :first, visible: false)
      expect(menu).to have_selector(".lazy-row-actions-loading", visible: false)
    end

    it "has the row actions URL data attribute" do
      visit "/cm_admin/demo_forms"

      dropdown = find('[data-controller="row-actions"]', match: :first, visible: false)
      expect(dropdown["data-row-actions-url-value"]).to be_present
    end
  end

  context "row_actions endpoint" do
    it "returns permitted action items as HTML" do
      visit "/cm_admin/demo_forms"

      page.execute_script("window._rowActionsResponse = null;")
      page.execute_script(<<~JS)
        fetch('/cm_admin/demo_forms/#{draft_form.id}/row_actions')
          .then(r => r.text())
          .then(html => { window._rowActionsResponse = html; });
      JS

      Timeout.timeout(5) do
        loop { break if page.evaluate_script("window._rowActionsResponse") }
      end

      response = page.evaluate_script("window._rowActionsResponse")
      expect(response).to be_present
      expect(response).to include("Edit")
    end

    it "returns 404 for a missing record" do
      visit "/cm_admin/demo_forms"

      page.execute_script("window._rowActionsStatus = null;")
      page.execute_script(<<~JS)
        fetch('/cm_admin/demo_forms/999999/row_actions')
          .then(r => { window._rowActionsStatus = r.status; });
      JS

      Timeout.timeout(5) do
        loop { break if page.evaluate_script("window._rowActionsStatus") }
      end

      status = page.evaluate_script("window._rowActionsStatus")
      expect(status).to eq(404)
    end
  end

  context "dropdown interaction" do
    it "loads action items when the dropdown is opened" do
      visit "/cm_admin/demo_forms"

      menu = find(".table-action-dropdown", match: :first, visible: false)
      expect(menu).not_to have_selector(".popup-option", visible: false)

      row = all("tbody tr").first
      row.hover
      row.find(".btn-ghost[data-bs-toggle='menu']").click

      using_wait_time(10) do
        expect(page).to have_selector(".popup-option", minimum: 1)
      end
    end

    it "renders no actions message when the user lacks permissions" do
      viewer_role = Catalyst::Role.create!(name: "Viewer #{SecureRandom.hex(4)}")
      %w[index show].each do |action|
        Catalyst::Permission.create!(ct_role_id: viewer_role.id, ar_model_name: "DemoForm",
          action_name: action, scope_name: "all")
      end
      viewer_user = FactoryBot.create(:user, ct_role: viewer_role)

      login_as(viewer_user)
      visit "/cm_admin/demo_forms"

      row = all("tbody tr").first
      row.hover
      row.find(".btn-ghost[data-bs-toggle='menu']").click

      using_wait_time(10) do
        expect(page).to have_selector(".table-action-dropdown", text: "No actions available")
      end
    end
  end
end
