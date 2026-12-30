require "rails_helper"

RSpec.describe "Sort - UI", type: :system do
  include Warden::Test::Helpers

  before { truncate_tables!(:users, :constants, :demo_forms) }

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  def first_row
    find("tbody tr:first-child")
  end

  def expect_rows_in_order(*names)
    names.each.with_index(1) do |name, position|
      expect(page).to have_css("tbody tr:nth-child(#{position})", text: name)
    end
  end

  context "User" do
    let!(:user_old) do
      FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Old",
        email: "alice_old@example.com",
        created_at: 3.days.ago, updated_at: 1.day.ago)
    end
    let!(:user_mid) do
      FactoryBot.create(:admin_user, first_name: "Bob", last_name: "Mid",
        email: "bob_mid@example.com",
        created_at: 2.days.ago, updated_at: 3.days.ago)
    end
    let!(:user_new) do
      FactoryBot.create(:admin_user, first_name: "Charlie", last_name: "New",
        email: "charlie_new@example.com",
        created_at: 1.day.ago, updated_at: 2.days.ago)
    end

    context "sort UI elements" do
      it "displays ascending and descending direction options" do
        visit "/catalyst/users"

        find("button.sort-button").click

        within(first(".sort-menu__row")) do
          expect(page).to have_css(".menu-item[data-bs-value='asc']", text: "Ascending", visible: :all)
          expect(page).to have_css(".menu-item[data-bs-value='desc']", text: "Descending", visible: :all)
        end
      end

      it "displays the reset sort button inside the dropdown" do
        visit "/catalyst/users"

        find("button.sort-button").click

        expect(page).to have_css('[data-action="click->sort#reset"]', text: "Reset")
      end

      it "lists configured sort columns as select options" do
        visit "/catalyst/users"

        find("button.sort-button").click

        within(first(".sort-menu__row")) do
          expect(page).to have_css(".menu-item", text: "Last Updated At", visible: :all)
          expect(page).to have_css(".menu-item", text: "Created At", visible: :all)
        end

        click_button "Add Sort"
        expect(page).to have_css(".sort-menu__row", count: 2)

        within(all(".sort-menu__row").last) do
          expect(page).to have_css(".combobox-toggle[data-sort-target='column']", text: "Select Column")
          expect(page).to have_css(".menu-item", text: "Last Updated At", visible: :all)
        end
      end

      it "shows the default sort column label on the sort button" do
        visit "/catalyst/users"

        expect(page).to have_css(".sort-column-label", text: "Created At")
      end
    end

    context "sort UI state reflects URL params" do
      it "pre-selects the sort column from URL params" do
        visit "/catalyst/users?sort[updated_at][dir]=asc"

        find("button.sort-button").click

        expect(page).to have_css(".sort-menu__row .combobox-toggle[data-sort-target='column']", text: "Last Updated At")
      end

      it "pre-selects the ascending direction when the sort direction is asc" do
        visit "/catalyst/users?sort[created_at][dir]=asc"

        find("button.sort-button").click

        expect(page).to have_css(".sort-menu__row .combobox-toggle[data-sort-target='direction']", text: "Ascending")
      end

      it "pre-selects the descending direction when the sort direction is desc" do
        visit "/catalyst/users?sort[created_at][dir]=desc"

        find("button.sort-button").click

        expect(page).to have_css(".sort-menu__row .combobox-toggle[data-sort-target='direction']", text: "Descending")
      end

      it "reflects the sort column in the sort button label via URL params" do
        visit "/catalyst/users?sort[updated_at][dir]=asc"

        expect(page).to have_css(".sort-column-label", text: "Last Updated At")
      end
    end

    context "sort JS interactions" do
      it "reorders records when sort column is changed via dropdown" do
        visit "/catalyst/users"

        expect(first_row).to have_text(user.full_name)

        find("button.sort-button").click
        select_combobox_option "Last Updated At", "input[name='sort_column']"

        expect_rows_in_order(user.full_name, user_old.full_name, user_new.full_name, user_mid.full_name)
      end

      it "reorders records when sort direction is changed" do
        visit "/catalyst/users?sort[created_at][dir]=desc"

        expect(first_row).to have_text(user.full_name)

        find("button.sort-button").click
        select_combobox_option "Ascending", "input[name='sort_direction']"

        expect(page).to have_css("tbody tr:first-child", text: user_old.full_name)
        expect(page).to have_current_path(/sort%5Bcreated_at%5D%5Bdir%5D=asc/, url: true)
      end

      it "removes applied sorts from the URL and reapplies the default sort on reset" do
        visit "/catalyst/users"

        find("button.sort-button").click
        select_combobox_option "Last Updated At", "input[name='sort_column']"
        expect(page).to have_css(".sort-column-label", text: "Last Updated At")

        expect(page).to have_current_path(/sort%5Bupdated_at%5D/, url: true)

        click_button "Reset"

        expect(page).to have_css(".sort-column-label", text: "Created At")
        expect(page).to have_no_current_path(/sort%5B/, url: true)
        expect(page).to have_css("tbody tr:first-child", text: user.full_name)
      end

      it "maintains sort when search is applied via JS" do
        visit "/catalyst/users?sort[created_at][dir]=asc"

        expect(first_row).to have_text(user_old.full_name)

        search_index_for("example.com")

        expect(page).to have_current_path(/[?&]filters=/, url: true)
        expect(page).to have_current_path(/sort%5Bcreated_at%5D%5Bdir%5D=asc/, url: true)
        expect(page).to have_css("tbody tr", count: 3)
        expect(page).to have_no_css("tbody tr", text: user.full_name)
        old_idx, mid_idx, new_idx = row_positions(user_old.full_name, user_mid.full_name, user_new.full_name)
        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end
    end
  end

  context "Constant" do
    let!(:const_a) { FactoryBot.create(:constant, name: "ZZZ Test Alpha #{Time.now.to_i}", created_at: 3.days.ago, constant_type: "currency", override_position: 200) }
    let!(:const_b) { FactoryBot.create(:constant, name: "ZZZ Test Beta #{Time.now.to_i + 1}", created_at: 2.days.ago, constant_type: "tag", override_position: 300) }
    let!(:const_c) { FactoryBot.create(:constant, name: "ZZZ Test Gamma #{Time.now.to_i + 2}", created_at: 1.day.ago, constant_type: "category", override_position: 100) }

    context "sort UI elements" do
      it "displays sort columns configured at model level" do
        visit "/catalyst/constants"

        find("button.sort-button").click

        within(first(".sort-menu__row")) do
          expect(page).to have_css(".menu-item", text: "Created At", visible: :all)
          expect(page).to have_css(".menu-item", text: "Position", visible: :all)
        end
      end
    end

    context "sort JS interactions" do
      it "reorders records when sort column is changed via dropdown" do
        visit "/catalyst/constants"

        expect(first_row).to have_text(const_c.name)

        find("button.sort-button").click
        select_combobox_option "Position", "input[name='sort_column']"

        expect_rows_in_order(const_b.name, const_a.name, const_c.name)
      end
    end
  end

  context "DemoForm" do
    let!(:form_old) do
      FactoryBot.create(:demo_form, name: "Old Form", user: user,
        created_at: 3.days.ago, updated_at: 1.day.ago)
    end
    let!(:form_mid) do
      FactoryBot.create(:demo_form, name: "Mid Form", user: user,
        created_at: 2.days.ago, updated_at: 3.days.ago)
    end
    let!(:form_new) do
      FactoryBot.create(:demo_form, name: "New Form", user: user,
        created_at: 1.day.ago, updated_at: 2.days.ago)
    end

    context "sort UI elements for default sort columns" do
      it "displays sort dropdown with auto-generated columns" do
        visit "/catalyst/demo_forms"

        find("button.sort-button").click

        within(first(".sort-menu__row")) do
          expect(page).to have_css(".menu-item", text: "Created At", visible: :all)
          expect(page).to have_css(".menu-item", text: "Updated At", visible: :all)
        end
      end
    end

    context "sort JS interactions" do
      it "reorders records when sort column is changed via dropdown" do
        visit "/catalyst/demo_forms"

        expect(page).to have_content(form_new.name)

        find("button.sort-button").click
        select_combobox_option "Updated At", "input[name='sort_column']"

        expect(page).to have_css("tbody tr:first-child", text: form_old.name)
      end

      it "reorders records when sort direction is toggled" do
        visit "/catalyst/demo_forms?sort[created_at][dir]=desc"

        expect(first_row).to have_text(form_new.name)

        find("button.sort-button").click
        select_combobox_option "Ascending", "input[name='sort_direction']"

        expect(page).to have_css("tbody tr:first-child", text: form_old.name)
      end

      it "maintains sort when search is applied via JS" do
        visit "/catalyst/demo_forms?sort[created_at][dir]=asc"

        expect(first_row).to have_text(form_old.name)

        search_index_for("Form")

        expect(page).to have_current_path(/[?&]filters=/, url: true)
        expect(page).to have_current_path(/sort%5Bcreated_at%5D%5Bdir%5D=asc/, url: true)
        expect(page).to have_field(with: "Form")
        expect(first_row).to have_text(form_old.name)
        old_idx, mid_idx, new_idx = row_positions(form_old.name, form_mid.name, form_new.name)
        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end
    end
  end

  context "UserForm" do
    let!(:form_with_null_age) do
      FactoryBot.create(:user_form, name: "Null Age Form", user: user, age: nil,
        created_at: 3.days.ago, updated_at: 1.day.ago, status: :published)
    end
    let!(:form_with_age) do
      FactoryBot.create(:user_form, name: "With Age Form", user: user, age: 25,
        created_at: 2.days.ago, updated_at: 3.days.ago, status: :draft)
    end
    let!(:form_with_high_age) do
      FactoryBot.create(:user_form, name: "High Age Form", user: user, age: 50,
        created_at: 1.day.ago, updated_at: 2.days.ago, status: :rejected)
    end

    context "sort_with UI elements" do
      it "displays custom sort columns in dropdown" do
        visit "/catalyst/user_forms"

        find("button.sort-button").click

        within(first(".sort-menu__row")) do
          expect(page).to have_css(".menu-item", text: "Created At", visible: :all)
          expect(page).to have_css(".menu-item", text: "Updated At", visible: :all)
          expect(page).to have_css(".menu-item", text: "Age", visible: :all)
          expect(page).to have_css(".menu-item", text: "Name", visible: :all)
          expect(page).to have_css(".menu-item", text: "User Full Name", visible: :all)
          expect(page).to have_css(".menu-item", text: "Status", visible: :all)
        end
      end
    end

    context "sort_with JS interactions" do
      it "reorders records when custom sort column is selected" do
        visit "/catalyst/user_forms"

        expect(page).to have_content(form_with_high_age.name)

        find("button.sort-button").click
        select_combobox_option "Age", "input[name='sort_column']"

        expect(page).to have_content(form_with_null_age.name)
      end

      it "keeps selected columns unique and restores a removed column" do
        visit "/catalyst/user_forms"

        find("button.sort-button").click
        click_button "Add Sort"

        rows = all(".sort-menu__row", visible: :all)
        within(rows.last) { select_combobox_option "Updated At", "input[name='sort_column']" }

        within(rows.first) do
          expect(page).to have_css(".menu-item", text: "Created At", visible: :all)
          expect(page).not_to have_css(".menu-item", text: "Updated At", visible: :all)
        end

        rows.last.find('[data-action="click->sort#remove"]').click

        within(all(".sort-menu__row", visible: :all).first) do
          expect(page).to have_css(".menu-item", text: "Updated At", visible: :all)
        end
      end

      it "reorders records when case insensitive name sort is applied" do
        form_z = FactoryBot.create(:user_form, name: "zebra Form", user: user, age: 30)
        form_a = FactoryBot.create(:user_form, name: "apple Form", user: user, age: 35)

        visit "/catalyst/user_forms"

        find("button.sort-button").click
        select_combobox_option "Name", "input[name='sort_column']"

        expect(page).to have_content(form_a.name)
        expect(page).to have_content(form_z.name)
      end

      it "reorders records when status custom sort is applied" do
        visit "/catalyst/user_forms"

        find("button.sort-button").click
        select_combobox_option "Status", "input[name='sort_column']"
        expect(page).to have_current_path(/sort%5Bstatus%5D/, url: true)
        select_combobox_option "Ascending", "input[name='sort_direction']"
        expect(page).to have_current_path(/sort%5Bstatus%5D%5Bdir%5D=asc/, url: true)

        # Should show published first, then draft, then rejected
        expect(page).to have_css("tbody tr:first-child", text: form_with_null_age.name) # published
        published_idx, draft_idx, rejected_idx = row_positions(form_with_null_age.name, form_with_age.name, form_with_high_age.name)
        expect(published_idx).to be < draft_idx
        expect(draft_idx).to be < rejected_idx
      end
    end

    context "sort_with UI state reflects URL params" do
      it "pre-selects custom sort column from URL params" do
        visit "/catalyst/user_forms?sort[age][dir]=asc"

        find("button.sort-button").click

        expect(page).to have_css(".sort-menu__row .combobox-toggle[data-sort-target='column']", text: "Age")
      end

      it "reflects custom sort column in sort button label" do
        visit "/catalyst/user_forms?sort[name][dir]=asc"

        expect(page).to have_css(".sort-column-label", text: "Name")
      end
    end
  end
end
