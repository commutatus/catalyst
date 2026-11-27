require "rails_helper"

RSpec.describe "Sort - Functionality", type: :request do
  before { truncate_tables!(:users) }

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before { catalyst_sign_in(user) }

  def index_with_raw_sort(model, sort)
    get catalyst_path(model, :index), params: {sort:}
    Catalyst::Testing::IndexPage.new(Catalyst::Testing::Dsl.model(model), response)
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

    context "default sort" do
      it "sorts by created_at descending by default" do
        expect(catalyst_index(User)).to list_records(user, user_new, user_mid, user_old).in_order
      end
    end

    context "sort by a declared column" do
      it "sorts by created_at ascending" do
        expect(catalyst_index(User, sort: {created_at: :asc})).to list_records(user_old, user_mid, user_new, user).in_order
      end

      it "sorts by created_at descending" do
        expect(catalyst_index(User, sort: {created_at: :desc})).to list_records(user, user_new, user_mid, user_old).in_order
      end

      it "sorts by updated_at ascending" do
        expect(catalyst_index(User, sort: {updated_at: :asc})).to list_records(user_mid, user_new, user_old, user).in_order
      end

      it "sorts by updated_at descending" do
        expect(catalyst_index(User, sort: {updated_at: :desc})).to list_records(user, user_old, user_new, user_mid).in_order
      end
    end

    context "sort combined with filters" do
      it "maintains sort order when search filter is applied" do
        index = catalyst_index(User, sort: {created_at: :asc}, search: "example.com")

        expect(index).to include_records(user_old, user_mid, user_new).in_order
      end

      it "applies sort to filtered results" do
        expect(catalyst_index(User, sort: {updated_at: :desc}, search: user_old.email)).to list_records(user_old)
      end
    end

    context "edge cases" do
      it "handles an empty sort direction gracefully" do
        expect(index_with_raw_sort(User, created_at: {dir: ""})).to include_records(user_new, user_old)
      end

      it "falls back to default sort when an unconfigured sort column is provided" do
        index = index_with_raw_sort(User, nonexistent_column: {dir: "asc"})

        expect(index).to list_records(user, user_new, user_mid, user_old).in_order
        expect(index.document.at_css(".sort-column-label").text).to include("Created At")
      end

      it "handles a sort param without a direction" do
        expect(index_with_raw_sort(User, created_at: {type: "timestamp"})).to include_records(user_new, user_old)
      end

      it "maintains sort with only the authenticated user" do
        [user_old, user_mid, user_new].each(&:destroy)

        index = catalyst_index(User, sort: {created_at: :asc})

        expect(index).to list_records(user)
        expect(index).to list_count(1)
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
        expect(catalyst_index(Constant)).to list_records(const_c, const_b, const_a).in_order
      end
    end

    context "sort by a declared column" do
      it "sorts by position ascending" do
        expect(catalyst_index(Constant, sort: {position: :asc})).to list_records(const_c, const_b, const_a).in_order
      end

      it "sorts by position descending" do
        expect(catalyst_index(Constant, sort: {position: :desc})).to list_records(const_a, const_b, const_c).in_order
      end

      it "sorts by created_at ascending" do
        expect(catalyst_index(Constant, sort: {created_at: :asc})).to list_records(const_a, const_b, const_c).in_order
      end
    end

    context "sort combined with filters" do
      it "sorts by position while filtering by search" do
        expect(catalyst_index(Constant, search: "Alpha", sort: {position: :asc})).to list_records(const_a)
      end

      it "sorts by created_at while filtering by search" do
        index = catalyst_index(Constant, search: "ZZZ Test", sort: {created_at: :asc})

        expect(index).to list_records(const_a, const_b, const_c).in_order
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
        expect(catalyst_index(DemoForm)).to include_records(form_new, form_mid, form_old).in_order
      end
    end

    context "sort by a declared column" do
      it "sorts by created_at ascending" do
        expect(catalyst_index(DemoForm, sort: {created_at: :asc})).to include_records(form_old, form_mid, form_new).in_order
      end

      it "sorts by updated_at ascending" do
        expect(catalyst_index(DemoForm, sort: {updated_at: :asc})).to include_records(form_mid, form_new, form_old).in_order
      end

      it "sorts by updated_at descending" do
        expect(catalyst_index(DemoForm, sort: {updated_at: :desc})).to include_records(form_old, form_new, form_mid).in_order
      end
    end

    context "sort combined with filters" do
      it "applies sort to filtered results" do
        index = catalyst_index(DemoForm, sort: {created_at: :asc}, search: "Form")

        expect(index).to include_records(form_old, form_mid, form_new).in_order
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
        index = catalyst_index(UserForm, sort: {age: :asc})

        expect(index).to include_records(form_with_null_age, form_with_age, form_with_high_age).in_order
      end

      it "sorts by name case insensitive using custom scope" do
        index = catalyst_index(UserForm, sort: {name: :asc})

        expect(index).to include_records(form_with_high_age, form_with_null_age, form_with_age).in_order
      end

      it "sorts by user full name using custom scope" do
        user_z = FactoryBot.create(:admin_user, first_name: "Zoe", last_name: "Zebra")
        user_a = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Apple")

        form_z = FactoryBot.create(:user_form, name: "Z User Form", user: user_z, age: 30)
        form_a = FactoryBot.create(:user_form, name: "A User Form", user: user_a, age: 35)

        expect(catalyst_index(UserForm, sort: {user_full_name: :asc})).to include_records(form_a, form_z).in_order
      end

      it "sorts by status using custom order (published first)" do
        index = catalyst_index(UserForm, sort: {status: :asc})

        expect(index).to include_records(form_with_null_age, form_with_age, form_with_high_age).in_order
      end

      it "sorts by status using custom order descending" do
        index = catalyst_index(UserForm, sort: {status: :desc})

        expect(index).to include_records(form_with_high_age, form_with_age, form_with_null_age).in_order
      end
    end

    context "sort_with combined with filters" do
      it "applies custom sort to filtered results" do
        index = catalyst_index(UserForm, sort: {age: :asc}, search: "Form")

        expect(index).to include_records(form_with_null_age, form_with_age, form_with_high_age).in_order
      end
    end
  end

  context "sort direction icons" do
    let!(:demo_form) { FactoryBot.create(:demo_form, name: "Icon Test Form", user: user) }

    def sort_icon(index) = index.document.at_css('[data-sort-target="icon"]')["class"]

    it "displays descending icon when default direction is desc" do
      expect(sort_icon(catalyst_index(User))).to include("fa-arrow-down-short-wide")
    end

    it "displays ascending icon when the sort direction is asc" do
      expect(sort_icon(catalyst_index(DemoForm, sort: {created_at: :asc}))).to include("fa-arrow-up-short-wide")
    end

    it "displays descending icon when the sort direction is desc" do
      expect(sort_icon(catalyst_index(DemoForm, sort: {created_at: :desc}))).to include("fa-arrow-down-short-wide")
    end
  end
end
