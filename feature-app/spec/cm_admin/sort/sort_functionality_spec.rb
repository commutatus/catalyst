require "rails_helper"

RSpec.describe "Sort - Functionality", type: :system do
  include Warden::Test::Helpers

  before do
    DemoForm.delete_all
    User.delete_all
  end

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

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

    context "default sort" do
      it "sorts by created_at descending by default" do
        visit "/cm_admin/users"

        new_idx, mid_idx, old_idx = row_positions(user_new.full_name, user_mid.full_name, user_old.full_name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end
    end

    context "sort via URL params" do
      it "sorts by created_at ascending" do
        visit "/cm_admin/users?sort[created_at][dir]=asc"

        old_idx, mid_idx, new_idx = row_positions(user_old.full_name, user_mid.full_name, user_new.full_name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end

      it "sorts by created_at descending" do
        visit "/cm_admin/users?sort[created_at][dir]=desc"

        new_idx, mid_idx, old_idx = row_positions(user_new.full_name, user_mid.full_name, user_old.full_name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end

      it "sorts by updated_at ascending" do
        visit "/cm_admin/users?sort[updated_at][dir]=asc"

        mid_idx, new_idx, old_idx = row_positions(user_mid.full_name, user_new.full_name, user_old.full_name)

        expect(mid_idx).to be < new_idx
        expect(new_idx).to be < old_idx
      end

      it "sorts by updated_at descending" do
        visit "/cm_admin/users?sort[updated_at][dir]=desc"

        old_idx, new_idx, mid_idx = row_positions(user_old.full_name, user_new.full_name, user_mid.full_name)

        expect(old_idx).to be < new_idx
        expect(new_idx).to be < mid_idx
      end
    end

    context "sort combined with filters" do
      it "maintains sort order when search filter is applied" do
        visit "/cm_admin/users?sort[created_at][dir]=asc&filters[search]=example.com"

        old_idx, mid_idx, new_idx = row_positions(user_old.full_name, user_mid.full_name, user_new.full_name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end

      it "applies sort to filtered results" do
        visit "/cm_admin/users?sort[updated_at][dir]=desc&filters[search]=#{user_old.email}"

        expect(page).to have_content(user_old.full_name)
        expect(page).not_to have_content(user_mid.full_name)
        expect(page).not_to have_content(user_new.full_name)
      end
    end

    context "edge cases" do
      it "handles an empty sort direction gracefully" do
        visit "/cm_admin/users?sort[created_at][dir]="

        expect(page).to have_content(user_new.full_name)
        expect(page).to have_content(user_old.full_name)
      end

      it "falls back to default sort when an unconfigured sort column is provided" do
        visit "/cm_admin/users?sort[nonexistent_column][dir]=asc"

        expect(page).to have_css(".sort-column-label", text: "Created At")
        new_idx, mid_idx, old_idx = row_positions(user_new.full_name, user_mid.full_name, user_old.full_name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end

      it "handles a sort param without a direction" do
        visit "/cm_admin/users?sort[created_at][type]=timestamp"

        expect(page).to have_content(user_new.full_name)
        expect(page).to have_content(user_old.full_name)
      end

      it "maintains sort with only the authenticated user" do
        [user_old, user_mid, user_new, other_user].each(&:destroy)

        visit "/cm_admin/users?sort[created_at][dir]=asc"

        expect(page).to have_content("1 user found")
      end
    end
  end

  context "Constant" do
    before { truncate_tables!(:constants) }

    let!(:const_a) do
      FactoryBot.create(:constant, name: "ZZZ Test Alpha #{Time.now.to_i}", created_at: 3.days.ago, constant_type: "currency", override_position: 3)
    end
    let!(:const_b) do
      FactoryBot.create(:constant, name: "ZZZ Test Beta #{Time.now.to_i + 1}", created_at: 2.days.ago, constant_type: "tag", override_position: 2)
    end
    let!(:const_c) do
      FactoryBot.create(:constant, name: "ZZZ Test Gamma #{Time.now.to_i + 2}", created_at: 1.day.ago, constant_type: "category",
                                   override_position: 1)
    end

    context "default sort" do
      it "sorts by created_at descending by default" do
        visit "/cm_admin/constants"

        gamma_idx, beta_idx, alpha_idx = row_positions(const_c.name, const_b.name, const_a.name)

        expect(gamma_idx).to be < beta_idx
        expect(beta_idx).to be < alpha_idx
      end
    end

    context "sort via URL params" do
      it "sorts by position ascending" do
        visit "/cm_admin/constants?sort[position][dir]=asc"

        gamma_idx, beta_idx, alpha_idx = row_positions(const_c.name, const_b.name, const_a.name)

        expect(gamma_idx).to be < beta_idx
        expect(beta_idx).to be < alpha_idx
      end

      it "sorts by position descending" do
        visit "/cm_admin/constants?sort[position][dir]=desc"

        alpha_idx, beta_idx, gamma_idx = row_positions(const_a.name, const_b.name, const_c.name)

        expect(alpha_idx).to be < beta_idx
        expect(beta_idx).to be < gamma_idx
      end

      it "sorts by created_at ascending" do
        visit "/cm_admin/constants?sort[created_at][dir]=asc"

        alpha_idx, beta_idx, gamma_idx = row_positions(const_a.name, const_b.name, const_c.name)

        expect(alpha_idx).to be < beta_idx
        expect(beta_idx).to be < gamma_idx
      end
    end

    context "sort combined with filters" do
      it "sorts by position while filtering by search" do
        visit "/cm_admin/constants?filters[search]=Alpha&sort[position][dir]=asc"

        expect(page).to have_content(const_a.name)
        expect(page).not_to have_content(const_b.name)
        expect(page).not_to have_content(const_c.name)
      end

      it "sorts by created_at while filtering by search" do
        visit "/cm_admin/constants?filters[search]=ZZZ Test&sort[created_at][dir]=asc"

        alpha_idx, beta_idx, gamma_idx = row_positions(const_a.name, const_b.name, const_c.name)

        expect(alpha_idx).to be < beta_idx
        expect(beta_idx).to be < gamma_idx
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

    context "default sort" do
      it "sorts by created_at descending by default" do
        visit "/cm_admin/demo_forms"

        new_idx, mid_idx, old_idx = row_positions(form_new.name, form_mid.name, form_old.name)

        expect(new_idx).to be < mid_idx
        expect(mid_idx).to be < old_idx
      end
    end

    context "sort via URL params" do
      it "sorts by created_at ascending" do
        visit "/cm_admin/demo_forms?sort[created_at][dir]=asc"

        old_idx, mid_idx, new_idx = row_positions(form_old.name, form_mid.name, form_new.name)

        expect(old_idx).to be < mid_idx
        expect(mid_idx).to be < new_idx
      end

      it "sorts by updated_at ascending" do
        visit "/cm_admin/demo_forms?sort[updated_at][dir]=asc"

        mid_idx, new_idx, old_idx = row_positions(form_mid.name, form_new.name, form_old.name)

        expect(mid_idx).to be < new_idx
        expect(new_idx).to be < old_idx
      end

      it "sorts by updated_at descending" do
        visit "/cm_admin/demo_forms?sort[updated_at][dir]=desc"

        old_idx, new_idx, mid_idx = row_positions(form_old.name, form_new.name, form_mid.name)

        expect(old_idx).to be < new_idx
        expect(new_idx).to be < mid_idx
      end
    end

    context "sort combined with filters" do
      it "applies sort to filtered results via URL params" do
        visit "/cm_admin/demo_forms?sort[created_at][dir]=asc&filters[search]=Form"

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

    context "sort_with custom scopes" do
      it "sorts by age with nulls first using custom scope" do
        visit "/cm_admin/user_forms?sort[age][dir]=asc"

        null_age_idx, age_idx, high_age_idx = row_positions(form_with_null_age.name, form_with_age.name, form_with_high_age.name)

        expect(null_age_idx).to be < age_idx
        expect(age_idx).to be < high_age_idx
      end

      it "sorts by name case insensitive using custom scope" do
        visit "/cm_admin/user_forms?sort[name][dir]=asc"

        high_age_idx, null_age_idx, age_idx = row_positions(form_with_high_age.name, form_with_null_age.name, form_with_age.name)

        expect(high_age_idx).to be < null_age_idx
        expect(null_age_idx).to be < age_idx
      end

      it "sorts by user full name using custom scope" do
        user_z = FactoryBot.create(:admin_user, first_name: "Zoe", last_name: "Zebra")
        user_a = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Apple")

        form_z = FactoryBot.create(:user_form, name: "Z User Form", user: user_z, age: 30)
        form_a = FactoryBot.create(:user_form, name: "A User Form", user: user_a, age: 35)

        visit "/cm_admin/user_forms?sort[user_full_name][dir]=asc"

        a_idx, z_idx = row_positions(form_a.name, form_z.name)

        expect(a_idx).to be < z_idx
      end

      it "sorts by status using custom order (published first)" do
        visit "/cm_admin/user_forms?sort[status][dir]=asc"

        published_idx, draft_idx, rejected_idx = row_positions(form_with_null_age.name, form_with_age.name, form_with_high_age.name)

        expect(published_idx).to be < draft_idx
        expect(draft_idx).to be < rejected_idx
      end

      it "sorts by status using custom order descending" do
        visit "/cm_admin/user_forms?sort[status][dir]=desc"

        rejected_idx, draft_idx, published_idx = row_positions(form_with_high_age.name, form_with_age.name, form_with_null_age.name)

        expect(rejected_idx).to be < draft_idx
        expect(draft_idx).to be < published_idx
      end
    end

    context "sort_with combined with filters" do
      it "applies custom sort to filtered results" do
        visit "/cm_admin/user_forms?sort[age][dir]=asc&filters[search]=Form"

        null_age_idx, age_idx, high_age_idx = row_positions(form_with_null_age.name, form_with_age.name, form_with_high_age.name)

        expect(null_age_idx).to be < age_idx
        expect(age_idx).to be < high_age_idx
      end
    end
  end

  context "sort direction icons" do
    let!(:demo_form) { FactoryBot.create(:demo_form, name: "Icon Test Form", user: user) }

    it "displays descending icon when default direction is desc" do
      visit "/cm_admin/users"

      expect(page).to have_css('[data-sort-target="icon"].fa-arrow-down-short-wide', visible: :all)
    end

    it "displays ascending icon when the sort direction is asc" do
      visit "/cm_admin/demo_forms?sort[created_at][dir]=asc"

      expect(page).to have_css('[data-sort-target="icon"].fa-arrow-up-short-wide', visible: :all)
    end

    it "displays descending icon when the sort direction is desc" do
      visit "/cm_admin/demo_forms?sort[created_at][dir]=desc"

      expect(page).to have_css('[data-sort-target="icon"].fa-arrow-down-short-wide', visible: :all)
    end
  end
end
