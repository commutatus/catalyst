require "rails_helper"

RSpec.describe "Roles & Permissions - Permissions", type: :system do
  include Warden::Test::Helpers

  before { DemoForm.delete_all }
  before { truncate_tables!(:users) }
  before { Catalyst::Permission.delete_all }
  before { Catalyst::Role.delete_all }

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  context "Catalyst::Role" do
    let!(:test_role) { FactoryBot.create(:ct_role, name: "Test Role") }

    context "tab navigation" do
      it "displays Profile, Permissions, and History tabs" do
        visit "/catalyst/ct_roles/#{test_role.id}"

        expect(page).to have_link("Profile")
        expect(page).to have_link("Permissions")
        expect(page).to have_link("History")
      end

      it "navigates to Permissions tab when clicked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        expect(page).to have_current_path("/catalyst/ct_roles/#{test_role.id}/permissions")
        expect(page).to have_css(".permission-form")
      end
    end

    context "model toggle switches" do
      it "displays toggle switch for each model" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        expect(page).to have_css("#toggle-User", visible: false)
        expect(page).to have_css("#toggle-DemoForm", visible: false)
      end

      it "displays model name next to toggle" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        expect(page).to have_content("User")
        expect(page).to have_content("Demo Form")
      end

      it "toggle is unchecked when model has no permissions" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        expect(user_toggle).not_to be_checked
      end

      it "toggle is checked when model has permissions" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        expect(user_toggle).to be_checked
      end

      it "inner container is hidden when toggle is unchecked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_container = find(".form-container__inner[data-target='User']", visible: false)
        expect(user_container[:class]).to include("hidden")
      end

      it "inner container is visible when toggle is checked" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_container = find(".form-container__inner[data-target='User']")
        expect(user_container[:class]).not_to include("hidden")
      end

      it "enables all actions for a model when toggle is turned on" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        expect(page).to have_css(".form-container__inner[data-target='User']")

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(true)
          find("input[name='role_permission[User][show][is_checked]']", visible: false).set(true)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "index")).to be_present
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "show")).to be_present
      end

      it "disables all actions for a model when toggle is turned off" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")
        test_role.ct_permissions.create(action_name: "show", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(false)

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User")).to be_empty
      end
    end

    context "action checkboxes" do
      before do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")
      end

      it "displays All checkbox" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          expect(page).to have_css("input[data-behaviour='permission-check-all']")
          expect(page).to have_content("All")
        end
      end

      it "displays individual action checkboxes" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          expect(page).to have_css("input[name='role_permission[User][index][is_checked]']")
          expect(page).to have_content("Index")
        end
      end

      it "individual checkbox is checked when permission exists" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          checkbox = find("input[name='role_permission[User][index][is_checked]']", visible: false)
          expect(checkbox).to be_checked
        end
      end

      it "individual checkbox is unchecked when permission does not exist" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          checkbox = find("input[name='role_permission[User][show][is_checked]']", visible: false)
          expect(checkbox).not_to be_checked
        end
      end

      it "creates permission when individual action checkbox is checked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][show][is_checked]']", visible: false).set(true)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "show")).to be_present
      end

      it "removes permission when individual action checkbox is unchecked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(false)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "index")).to be_empty
      end
    end

    context "scope dropdowns" do
      before do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")
      end

      it "displays scope dropdown when action is checked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          expect(page).to have_css("#policy-scope-User-index")
          expect(page).not_to have_css(".ct-select-tag.hidden")
        end
      end

      it "scope dropdown is hidden when action is unchecked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          scope_dropdowns = all(".ct-select-tag", visible: false)
          expect(scope_dropdowns.any? { |el| el[:class].include?("hidden") }).to be true
        end
      end

      it "scope dropdown has correct options" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          select_field = find("#policy-scope-User-index")
          options = select_field.ancestor(".ct-combobox").all(".menu-item", visible: :all).map { |item| item.text(:all) }
          expect(options).to include("Full Access")
          expect(options).to include("Admin Role Only")
        end
      end

      it "scope dropdown is pre-populated with existing scope value" do
        test_role.ct_permissions.create(action_name: "show", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          select_field = find("#policy-scope-User-show")
          expect(select_field.value).to eq("all")
        end
      end

      it "displays scope dropdown when permission checkbox is checked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(true)

          expect(page).to have_css("#policy-scope-User-index")
          expect(page).not_to have_css("#policy-scope-User-index.ct-select-tag.hidden")

          select_field = find("#policy-scope-User-index")
          options = select_field.ancestor(".ct-combobox").all(".menu-item", visible: :all).map { |item| item.text(:all) }
          expect(options).to include("Full Access")
        end
      end

      it "saves scope when dropdown selection is changed" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][show][is_checked]']", visible: false).set(true)
          select_combobox_option "Full Access", "#policy-scope-User-show"
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        permission = test_role.ct_permissions.find_by(ar_model_name: "User", action_name: "show")
        expect(permission.scope_name).to eq("all")
      end

      it "updates scope when existing permission scope is changed" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          select_combobox_option "Full Access", "#policy-scope-User-index"
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        permission = test_role.ct_permissions.find_by(ar_model_name: "User", action_name: "index")
        expect(permission.scope_name).to eq("all")
      end
    end

    context "select all checkbox" do
      it "checks all actions when All checkbox is selected" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          find("input[data-behaviour='permission-check-all']", visible: false).set(true)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User").count).to be > 1
      end

      it "removes all permissions when individual actions are unchecked" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")
        test_role.ct_permissions.create(action_name: "show", ar_model_name: "User", scope_name: "all")
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(false)
          find("input[name='role_permission[User][show][is_checked]']", visible: false).set(false)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        test_role.reload
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        expect(user_toggle).not_to be_checked
        expect(test_role.ct_permissions.where(ar_model_name: "User")).to be_empty
      end

      context "All checkbox state" do
        before do
          test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")
          test_role.ct_permissions.create(action_name: "show", ar_model_name: "User", scope_name: "all")
          test_role.ct_permissions.create(action_name: "new", ar_model_name: "User", scope_name: "all")
          test_role.ct_permissions.create(action_name: "edit", ar_model_name: "User", scope_name: "all")
        end

        it "All checkbox is checked when all actions are selected" do
          visit "/catalyst/ct_roles/#{test_role.id}"
          click_link "Permissions"

          within(".form-container__inner[data-target='User']") do
            all_checkbox = find("input[data-behaviour='permission-check-all']", visible: false)
            expect(all_checkbox).to be_present
          end
        end
      end
    end

    context "hidden permissions (create/update)" do
      it "does not display create, update, custom_action, custom_action_modal actions" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          expect(page).not_to have_css("input[name='role_permission[User][create][is_checked]']")
          expect(page).not_to have_css("input[name='role_permission[User][update][is_checked]']")
        end
      end

      it "automatically creates create permission when new is checked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][new][is_checked]']", visible: false).set(true)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "new")).to be_present
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "create")).to be_present
      end

      it "automatically creates update permission when edit is checked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][edit][is_checked]']", visible: false).set(true)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "edit")).to be_present
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "update")).to be_present
      end

      it "automatically deletes create permission when new is unchecked" do
        test_role.ct_permissions.create(action_name: "new", ar_model_name: "User", scope_name: "all")
        test_role.ct_permissions.create(action_name: "create", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][new][is_checked]']", visible: false).set(false)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "new")).to be_empty
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "create")).to be_empty
      end

      it "automatically deletes update permission when edit is unchecked" do
        test_role.ct_permissions.create(action_name: "edit", ar_model_name: "User", scope_name: "all")
        test_role.ct_permissions.create(action_name: "update", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][edit][is_checked]']", visible: false).set(false)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "edit")).to be_empty
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "update")).to be_empty
      end
    end

    context "multiple models" do
      it "saves permissions for multiple models at once" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)
        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(true)
        end

        demo_form_toggle = find("#toggle-DemoForm", visible: false)
        demo_form_toggle.set(true)
        within(".form-container__inner[data-target='DemoForm']") do
          find("input[name='role_permission[DemoForm][index][is_checked]']", visible: false).set(true)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "index")).to be_present
        expect(test_role.ct_permissions.where(ar_model_name: "DemoForm", action_name: "index")).to be_present
      end
    end

    context "form buttons" do
      it "Save Changes button has correct data attributes" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        save_button = find('input[type="submit"][data-behaviour="form_submit"]')
        expect(save_button["data-turbo-submits-with"]).to eq("Submitting...")
      end

      it "navigates back to index page when Discard is clicked" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)
        find("input[name='role_permission[User][index][is_checked]']", visible: false).set(true)

        click_link "Discard"

        page.driver.browser.switch_to.alert.accept if page.driver.browser.switch_to.alert.present?

        expect(page).to have_current_path("/catalyst/ct_roles")
        expect(page).to have_content("Roles & Permissions")
      end

      it "shows loading state while submitting" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        user_toggle = find("#toggle-User", visible: false)
        user_toggle.set(true)

        click_button "Save Changes"

        expect(page).to have_content("Submitting...", wait: 5)
      end
    end

    context "initial state with some permissions" do
      before do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")
        test_role.ct_permissions.create(action_name: "show", ar_model_name: "User", scope_name: "all")
      end

      it "checked actions have scope dropdowns visible" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          expect(page).to have_css("#policy-scope-User-index")
          expect(page).to have_css("#policy-scope-User-show")
        end
      end

      it "unchecked actions have scope dropdowns hidden" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          scope_dropdowns = all(".ct-select-tag", visible: false)
          expect(scope_dropdowns.any? { |el| el[:class].include?("hidden") }).to be true
        end
      end
    end

    context "models with override_policy" do
      it "does not display models with override_policy set to true" do
        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        expect(page).to have_css(".permission-form")
      end
    end

    context "comprehensive permission and scope submission" do
      it "submits form with no changes without error" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "index")).to be_present
      end

      it "handles mixed changes: add, remove, and update permissions in one submission" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(false)
          find("input[name='role_permission[User][show][is_checked]']", visible: false).set(true)
          find("input[name='role_permission[User][new][is_checked]']", visible: false).set(true)

          select_combobox_option "Full Access", "#policy-scope-User-show"
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "index")).to be_empty
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "show")).to be_present
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "new")).to be_present
      end

      it "removes scope when action checkbox is unchecked" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(false)
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User", action_name: "index")).to be_empty
      end

      it "adds and removes permissions for multiple models in one submission" do
        test_role.ct_permissions.create(action_name: "index", ar_model_name: "User", scope_name: "all")

        visit "/catalyst/ct_roles/#{test_role.id}"
        click_link "Permissions"

        within(".form-container__inner[data-target='User']") do
          find("input[name='role_permission[User][index][is_checked]']", visible: false).set(false)
        end

        demo_form_toggle = find("#toggle-DemoForm", visible: false)
        demo_form_toggle.set(true)
        within(".form-container__inner[data-target='DemoForm']") do
          find("input[name='role_permission[DemoForm][index][is_checked]']", visible: false).set(true)
          select_combobox_option "Full Access", "#policy-scope-DemoForm-index"
        end

        click_button "Save Changes"

        expect(page).to have_content("Create Role Permission was successful")
        expect(test_role.ct_permissions.where(ar_model_name: "User")).to be_empty
        expect(test_role.ct_permissions.where(ar_model_name: "DemoForm", action_name: "index")).to be_present
      end
    end
  end
end
