require "rails_helper"

RSpec.describe "Roles & Permissions - Index", type: :system do
  include Warden::Test::Helpers

  before { DemoForm.delete_all }
  before { truncate_tables!(:users) }
  before { Catalyst::Permission.delete_all }
  before { Catalyst::Role.delete_all }

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  context "Catalyst::Role" do
    let(:extra_role_count) { 1 }

    context "with roles" do
      let!(:admin_role) do
        FactoryBot.create(:ct_role, name: "Admin Role", default_redirect_path: "/catalyst/users",
          created_at: 5.days.ago, updated_at: 3.days.ago)
      end
      let!(:user_role) do
        FactoryBot.create(:ct_role, name: "User Role", default_redirect_path: "/catalyst/demo_forms",
          created_at: 1.year.ago, updated_at: 1.year.ago)
      end

      context "page elements" do
        it "displays correct page title" do
          visit "/catalyst/ct_roles"

          expect(page).to have_content("Roles & Permissions")
        end

        it "displays search input with correct placeholder" do
          visit "/catalyst/ct_roles"

          search_input = find(search_input_selector)
          expect(search_input).to be_present
          expect(search_input[:placeholder]).to eq("Search")
        end

        it "displays Add button" do
          visit "/catalyst/ct_roles"

          expect(page).to have_link("Add")
        end

        it "displays bulk action dropdown" do
          visit "/catalyst/ct_roles"

          first('input[data-behaviour="bulk-action-checkbox"]').check
          expect(page).to have_button("Export")
        end

        it "opens export permissions modal when Export is clicked" do
          visit "/catalyst/ct_roles"

          first('input[data-behaviour="bulk-action-checkbox"]').check
          find(".bulk-action-bar [data-bs-toggle='menu']").click
          find(".bulk-action-item", text: "Export Permissions").click

          expect(page).to have_content("Export Permissions")
          expect(page).to have_content("Export permissions of all selected roles to an Excel file.")
        end

        it "displays Import button" do
          visit "/catalyst/ct_roles"

          expect(page).to have_link("Import")
        end
      end

      context "table columns" do
        def admin_role_cell(header)
          find("tbody tr", text: "Admin Role").find("td[data-label='#{header}']")
        end

        it "displays Name column" do
          visit "/catalyst/ct_roles"

          expect(page).to have_content("NAME")
          expect(page).to have_content("Admin Role")
          expect(page).to have_content("User Role")
        end

        it "displays Created At column with formatted date" do
          visit "/catalyst/ct_roles"

          expect(admin_role_cell("Created At")).to have_content(admin_role.created_at.strftime("%d %b, %Y"))
        end

        it "displays Updated At column with formatted date" do
          visit "/catalyst/ct_roles"

          expect(admin_role_cell("Updated At")).to have_content(admin_role.updated_at.strftime("%d %b, %Y"))
        end

        it "displays record count" do
          visit "/catalyst/ct_roles"

          expect(page).to have_content("#{2 + extra_role_count} roles found")
        end
      end

      context "sorting buttons" do
        it "displays sort buttons for Created At and Updated At" do
          visit "/catalyst/ct_roles"

          expect(page).to have_css("button.sort-button")
        end
      end

      context "row actions" do
        it "displays view action for each role" do
          visit "/catalyst/ct_roles"

          expect(page).to have_css("a[href*='/catalyst/ct_roles/#{admin_role.id}']")
          expect(page).to have_css("a[href*='/catalyst/ct_roles/#{user_role.id}']")
        end
      end

      context "bulk selection" do
        it "displays bulk checkbox for each row" do
          visit "/catalyst/ct_roles"

          expect(page).to have_css('input[data-behaviour="bulk-action-checkbox"]', count: 2 + extra_role_count)
        end

        it "displays select all checkbox in header" do
          visit "/catalyst/ct_roles"

          expect(page).to have_css('input[data-behaviour="bulk-action-select-all"]')
        end
      end

      context "CRUD operations" do
        it "creates a new role with valid attributes" do
          visit "/catalyst/ct_roles"
          click_link "Add"

          fill_in "Name", with: "New Test Role"
          fill_in "ct_role_default_redirect_path", with: "/catalyst/users"
          click_button "Submit"

          expect(page).to have_content("New Test Role")
          expect(Catalyst::Role.find_by(name: "New Test Role")).to be_present
        end

        it "shows validation error when creating role with invalid redirect path" do
          visit "/catalyst/ct_roles"
          click_link "Add"

          fill_in "Name", with: "Invalid Path Role"
          fill_in "ct_role_default_redirect_path", with: "/invalid/path"
          click_button "Submit"

          expect(page).to have_content("Default redirect path should be valid rails path")
        end

        it "edits an existing role" do
          visit "/catalyst/ct_roles"
          find("a[href*='/catalyst/ct_roles/#{admin_role.id}']").click

          click_link "Edit"
          fill_in "Name", with: "Updated Admin Role"
          fill_in "ct_role_default_redirect_path", with: "/catalyst/demo_forms"
          click_button "Submit"

          expect(page).to have_content("Updated Admin Role")
          expect(admin_role.reload.name).to eq("Updated Admin Role")
          expect(admin_role.reload.default_redirect_path).to eq("/catalyst/demo_forms")
        end

        it "views role details on show page" do
          visit "/catalyst/ct_roles"
          find("a[href*='/catalyst/ct_roles/#{admin_role.id}']").click

          expect(page).to have_content("Admin Role")
          expect(page).to have_content("/catalyst/users")
          expect(page).to have_content("Profile")
          expect(page).to have_content("Permissions")
          expect(page).to have_content("History")
        end

        it "deletes a role" do
          visit "/catalyst/ct_roles"

          rows = all("tbody tr")

          admin_row = rows.find { |row| row.text.include?("Admin Role") }

          admin_row.hover

          admin_row.find(".btn-ghost[data-bs-toggle='menu']").click

          find(".popup-option.fg-danger", text: "Delete").click

          click_button "Delete"
          expect(page).to have_content("was deleted")
          expect(page).not_to have_content("Admin Role")
          expect(Catalyst::Role.find_by(id: admin_role.id)).to be_nil
        end
      end

      context "search functionality" do
        it "filters roles by name using search input" do
          visit "/catalyst/ct_roles"

          search_index_for("Admin")

          expect(page).to have_content("Admin Role")
          expect(page).not_to have_content("User Role")
        end

        it "shows all roles when search input is cleared" do
          visit "/catalyst/ct_roles"

          search_index_for("Admin")
          expect(page).not_to have_content("User Role")

          search_index_for("")

          expect(page).to have_content("Admin Role")
          expect(page).to have_content("User Role")
        end

        it "displays no results when search term does not match any role" do
          visit "/catalyst/ct_roles"

          search_index_for("NonExistent")

          expect(page).not_to have_content("Admin Role")
          expect(page).not_to have_content("User Role")
        end

        it "filters roles with partial match" do
          visit "/catalyst/ct_roles"

          search_index_for("Adm")

          expect(page).to have_content("Admin Role")
          expect(page).not_to have_content("User Role")
        end
      end
    end
  end
end
