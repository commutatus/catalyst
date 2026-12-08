require "rails_helper"

RSpec.describe "Filters - Functionality", type: :request do
  let(:user) { catalyst_sign_in }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let(:recent_dates) { 2.days.ago.to_date..Date.current }

  before { user }

  shared_examples "the declared filters" do |model|
    context "search filter" do
      it "filters records by name" do
        index = catalyst_index(model, search: "Alpha")

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form, gamma_form)
      end

      it "returns no results for a non-matching search" do
        expect(catalyst_index(model, search: "NonExistentXYZ")).to list_count(0)
      end
    end

    context "multi_select filter (status)" do
      it "filters by a single status" do
        index = catalyst_index(model, filters: {status: "draft"})

        expect(index).to include_records(beta_form)
        expect(index).not_to list_records(alpha_form, gamma_form)
      end

      it "filters by multiple statuses" do
        index = catalyst_index(model, filters: {status: %w[draft rejected]})

        expect(index).to include_records(beta_form, gamma_form)
        expect(index).not_to list_records(alpha_form)
      end
    end

    context "single_select filter (user_id)" do
      it "filters by user" do
        index = catalyst_index(model, filters: {user_id: user})

        expect(index).to include_records(alpha_form, gamma_form)
        expect(index).not_to list_records(beta_form)
      end
    end

    context "range filter (age)" do
      it "filters by age range" do
        index = catalyst_index(model, filters: {age: 20..30})

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form, gamma_form)
      end
    end

    context "date filter (created_at)" do
      it "filters by created_at date range" do
        index = catalyst_index(model, filters: {created_at: recent_dates})

        expect(index).to include_records(alpha_form, gamma_form)
        expect(index).not_to list_records(beta_form)
      end
    end

    context "string filter (email)" do
      it "filters records by substring" do
        index = catalyst_index(model, filters: {email: "alpha"})

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form, gamma_form)
      end
    end
  end

  context "without filter_with (DemoForm)" do
    let!(:alpha_form) do
      FactoryBot.create(:demo_form, name: "Alpha Record", status: :published, age: 25,
        email: "alpha@example.com",
        user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end
    let!(:beta_form) do
      FactoryBot.create(:demo_form, name: "Beta Record", status: :draft, age: 70,
        email: "beta@example.com",
        user: other_user, created_at: 1.year.ago, updated_at: 1.year.ago)
    end
    let!(:gamma_form) do
      FactoryBot.create(:demo_form, name: "Gamma Record", status: :rejected, age: 40,
        email: "gamma@example.com",
        user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    it_behaves_like "the declared filters", DemoForm

    context "search filter" do
      it "is case insensitive" do
        index = catalyst_index(DemoForm, search: "alpha")

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form)
      end

      it "supports partial match" do
        index = catalyst_index(DemoForm, search: "Alph")

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form)
      end
    end

    context "multi_select filter (status)" do
      it "shows all records when no status filter is applied" do
        expect(catalyst_index(DemoForm)).to include_records(alpha_form, beta_form, gamma_form)
      end
    end

    context "single_select filter (user_id)" do
      it "shows other user records when filtering by other user" do
        index = catalyst_index(DemoForm, filters: {user_id: other_user})

        expect(index).to list_records(beta_form)
      end
    end

    context "range filter (age)" do
      it "includes records at the boundary values" do
        index = catalyst_index(DemoForm, filters: {age: 40..70})

        expect(index).to include_records(gamma_form, beta_form)
        expect(index).not_to list_records(alpha_form)
      end
    end

    context "date filter (updated_at)" do
      it "filters by updated_at date range" do
        index = catalyst_index(DemoForm, filters: {updated_at: recent_dates})

        expect(index).to include_records(alpha_form, gamma_form)
        expect(index).not_to list_records(beta_form)
      end
    end

    context "string filter (email)" do
      let!(:percent_form) do
        FactoryBot.create(:demo_form, name: "Delta Record", status: :draft, age: 30,
          email: "delta_100%@example.com",
          user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
      end
      let!(:no_email_form) do
        FactoryBot.create(:demo_form, name: "Epsilon Record", status: :draft, age: 50,
          email: nil,
          user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
      end

      def advanced_email(condition, value = nil)
        catalyst_index(DemoForm, advanced: [{filter: :email, condition:, value:}])
      end

      it "is case insensitive" do
        index = catalyst_index(DemoForm, filters: {email: "ALPHA"})

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form)
      end

      it "trims whitespace before applying" do
        index = catalyst_index(DemoForm, filters: {email: " alpha "})

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form)
      end

      it "applies no filter for a whitespace-only value" do
        expect(catalyst_index(DemoForm, filters: {email: " "})).to include_records(alpha_form, beta_form, gamma_form)
      end

      it "matches wildcard characters literally" do
        index = catalyst_index(DemoForm, filters: {email: "%"})

        expect(index).to include_records(percent_form)
        expect(index).not_to list_records(alpha_form)
      end

      it "applies a contains match via the advanced filter by default" do
        index = advanced_email(:contains, "alpha")

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form)
      end

      it "supports the is condition via the advanced filter" do
        index = advanced_email(:is, "ALPHA@EXAMPLE.COM")

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form)
      end

      it "includes NULL rows for the is_not condition" do
        index = advanced_email(:is_not, "alpha@example.com")

        expect(index).to include_records(beta_form, no_email_form)
        expect(index).not_to list_records(alpha_form)
      end

      it "includes NULL rows for the does_not_contain condition" do
        index = advanced_email(:does_not_contain, "example.com")

        expect(index).to include_records(no_email_form)
        expect(index).not_to list_records(alpha_form, beta_form)
      end

      it "matches NULL and empty string values for the is_empty condition" do
        index = advanced_email(:is_empty)

        expect(index).to include_records(no_email_form)
        expect(index).not_to list_records(alpha_form)
      end

      it "matches neither NULL nor empty string values for the is_not_empty condition" do
        index = advanced_email(:is_not_empty)

        expect(index).to include_records(alpha_form, percent_form)
        expect(index).not_to list_records(no_email_form)
      end
    end

    context "combined filters" do
      it "applies search and multi-select filters together" do
        expect(catalyst_index(DemoForm, search: "Record", filters: {status: "published"})).to list_records(alpha_form)
      end

      it "applies status and range filters together" do
        index = catalyst_index(DemoForm, filters: {status: "published", age: 20..30})

        expect(index).to include_records(alpha_form)
        expect(index).not_to list_records(beta_form, gamma_form)
      end
    end

    context "empty filter handling" do
      it "returns all records when search filter is empty" do
        expect(catalyst_index(DemoForm, search: "")).to include_records(alpha_form, beta_form, gamma_form)
      end

      it "handles invalid filter params gracefully" do
        get catalyst_path(DemoForm, :index), params: {filters: {invalid_type: "test"}}

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Demo Form")
      end
    end
  end

  context "with filter_with (UserForm)" do
    let!(:alpha_form) do
      FactoryBot.create(:user_form, name: "Alpha Record", status: :published, age: 25,
        email: "alpha@example.com",
        user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end
    let!(:beta_form) do
      FactoryBot.create(:user_form, name: "Beta Record", status: :draft, age: 70,
        email: "beta@example.com",
        user: other_user, created_at: 1.year.ago, updated_at: 1.year.ago)
    end
    let!(:gamma_form) do
      FactoryBot.create(:user_form, name: "Gamma Record", status: :rejected, age: 40,
        email: "gamma@example.com",
        user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    it_behaves_like "the declared filters", UserForm

    context "range filter (custom scope)" do
      it "handles a partial range" do
        index = catalyst_index(UserForm, filters: {age: "30 to "})

        expect(index).to include_records(beta_form, gamma_form)
        expect(index).not_to list_records(alpha_form)
      end
    end
  end
end
