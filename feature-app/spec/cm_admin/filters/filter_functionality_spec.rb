require "rails_helper"

RSpec.describe "Filters - Functionality", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let(:from_date) { 2.days.ago.strftime("%Y-%m-%d") }
  let(:to_date) { Date.today.strftime("%Y-%m-%d") }

  before do
    login_as(user)
  end

  context "without filter_with (DemoForm)" do
    let!(:alpha_form) do
      FactoryBot.create(:demo_form, name: 'Alpha Record', status: :published, age: 25,
                                    email: 'alpha@example.com',
                                    user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end
    let!(:beta_form) do
      FactoryBot.create(:demo_form, name: 'Beta Record', status: :draft, age: 70,
                                    email: 'beta@example.com',
                                    user: other_user, created_at: 1.year.ago, updated_at: 1.year.ago)
    end
    let!(:gamma_form) do
      FactoryBot.create(:demo_form, name: 'Gamma Record', status: :rejected, age: 40,
                                    email: 'gamma@example.com',
                                    user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    context "search filter" do
      it "filters records by name via URL" do
        visit "/cm_admin/demo_forms?filters[search]=Alpha"

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
        expect(page).not_to have_content("Gamma Record")
      end

      it "returns no results for non-matching search" do
        visit "/cm_admin/demo_forms?filters[search]=NonExistentXYZ"

        expect(page).to have_content("0 demo forms found")
      end

      it "is case insensitive" do
        visit "/cm_admin/demo_forms?filters[search]=alpha"

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
      end

      it "supports partial match" do
        visit "/cm_admin/demo_forms?filters[search]=Alph"

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
      end

      it "populates search input with the applied search value" do
        visit "/cm_admin/demo_forms?filters[search]=Alpha"

        search_input = find('[data-filter-target="searchInput"]')
        expect(search_input.value).to eq("Alpha")
      end

      it "filters records by typing into search input" do
        visit "/cm_admin/demo_forms"

        search_index_for("Alpha Record")

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
      end
    end

    context "multi_select filter (status)" do
      it "filters by single status via URL" do
        visit "/cm_admin/demo_forms?filters[multi_select][status][]=draft"

        expect(page).to have_content("Beta Record")
        expect(page).not_to have_content("Alpha Record")
        expect(page).not_to have_content("Gamma Record")
      end

      it "filters by multiple statuses via URL" do
        visit "/cm_admin/demo_forms?filters[multi_select][status][]=draft&filters[multi_select][status][]=rejected"

        expect(page).to have_content("Beta Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Alpha Record")
      end

      it "shows all records when no status filter is applied" do
        visit "/cm_admin/demo_forms"

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Beta Record")
        expect(page).to have_content("Gamma Record")
      end
    end

    context "single_select filter (user_id)" do
      it "filters by user_id via URL" do
        visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{user.id}"

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Beta Record")
      end

      it "shows other user records when filtering by other user" do
        visit "/cm_admin/demo_forms?filters[single_select][user_id]=#{other_user.id}"

        expect(page).to have_content("Beta Record")
        expect(page).not_to have_content("Alpha Record")
        expect(page).not_to have_content("Gamma Record")
      end
    end

    context "range filter (age)" do
      it "filters by age range via URL" do
        visit "/cm_admin/demo_forms?filters[range][age]=18+to+30"

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Gamma Record")
        expect(page).not_to have_content("Beta Record")
      end

      it "includes records at the boundary values" do
        visit "/cm_admin/demo_forms?filters[range][age]=40+to+80"

        expect(page).to have_content("Gamma Record")
        expect(page).to have_content("Beta Record")
        expect(page).not_to have_content("Alpha Record")
      end
    end

    context "date filter (created_at)" do
      it "filters by created_at date range via URL" do
        visit "/cm_admin/demo_forms?filters[date][created_at]=#{from_date}+to+#{to_date}"

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Beta Record")
      end
    end

    context "date filter (updated_at)" do
      it "filters by updated_at date range via URL" do
        visit "/cm_admin/demo_forms?filters[date][updated_at]=#{from_date}+to+#{to_date}"

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Beta Record")
      end
    end

    context 'string filter (email)' do
      let!(:percent_form) do
        FactoryBot.create(:demo_form, name: 'Delta Record', status: :draft, age: 30,
                                      email: 'delta_100%@example.com',
                                      user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
      end
      let!(:no_email_form) do
        FactoryBot.create(:demo_form, name: 'Epsilon Record', status: :draft, age: 50,
                                      email: nil,
                                      user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
      end

      def demo_forms_url(filters)
        "/cm_admin/demo_forms?filters=#{CmAdmin::Utils.encode_filter_params(filters)}"
      end

      it 'filters records by substring via URL' do
        visit '/cm_admin/demo_forms?filters[string][email]=alpha'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end

      it 'is case insensitive' do
        visit '/cm_admin/demo_forms?filters[string][email]=ALPHA'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'trims whitespace before applying' do
        visit '/cm_admin/demo_forms?filters[string][email]=+alpha+'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'applies no filter for a whitespace-only value' do
        visit '/cm_admin/demo_forms?filters[string][email]=+'

        expect(page).to have_content('Alpha Record')
        expect(page).to have_content('Beta Record')
        expect(page).to have_content('Gamma Record')
      end

      it 'matches wildcard characters literally' do
        visit '/cm_admin/demo_forms?filters[string][email]=%25'

        expect(page).to have_content('Delta Record')
        expect(page).not_to have_content('Alpha Record')
      end

      it 'applies a contains match via the advanced filter by default' do
        visit demo_forms_url('advanced' => [
                               { 'filter_name' => 'email', 'filter_type' => 'string', 'operator' => 'and',
                                 'condition' => 'contains', 'value' => 'alpha' }
                             ])

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'supports the is condition via the advanced filter' do
        visit demo_forms_url('advanced' => [
                               { 'filter_name' => 'email', 'filter_type' => 'string', 'operator' => 'and',
                                 'condition' => 'is', 'value' => 'ALPHA@EXAMPLE.COM' }
                             ])

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'includes NULL rows for the is_not condition' do
        visit demo_forms_url('advanced' => [
                               { 'filter_name' => 'email', 'filter_type' => 'string', 'operator' => 'and',
                                 'condition' => 'is_not', 'value' => 'alpha@example.com' }
                             ])

        expect(page).to have_content('Beta Record')
        expect(page).to have_content('Epsilon Record')
        expect(page).not_to have_content('Alpha Record')
      end

      it 'includes NULL rows for the does_not_contain condition' do
        visit demo_forms_url('advanced' => [
                               { 'filter_name' => 'email', 'filter_type' => 'string', 'operator' => 'and',
                                 'condition' => 'does_not_contain', 'value' => 'example.com' }
                             ])

        expect(page).to have_content('Epsilon Record')
        expect(page).not_to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end

      it 'matches NULL and empty string values for the is_empty condition' do
        visit demo_forms_url('advanced' => [
                               { 'filter_name' => 'email', 'filter_type' => 'string', 'operator' => 'and',
                                 'condition' => 'is_empty', 'value' => nil }
                             ])

        expect(page).to have_content('Epsilon Record')
        expect(page).not_to have_content('Alpha Record')
      end

      it 'matches neither NULL nor empty string values for the is_not_empty condition' do
        visit demo_forms_url('advanced' => [
                               { 'filter_name' => 'email', 'filter_type' => 'string', 'operator' => 'and',
                                 'condition' => 'is_not_empty', 'value' => nil }
                             ])

        expect(page).to have_content('Alpha Record')
        expect(page).to have_content('Delta Record')
        expect(page).not_to have_content('Epsilon Record')
      end
    end

    context 'combined filters' do
      it 'applies search and multi-select filters together' do
        visit '/cm_admin/demo_forms?filters[search]=Record&filters[multi_select][status][]=published'

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
        expect(page).not_to have_content("Gamma Record")
      end

      it "applies status and range filters together" do
        visit "/cm_admin/demo_forms?filters[multi_select][status][]=published&filters[range][age]=20+to+30"

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
        expect(page).not_to have_content("Gamma Record")
      end
    end

    context "clear filters" do
      it "shows clear all button when filters are applied" do
        visit "/cm_admin/demo_forms?filters[search]=Alpha"

        expect(page).to have_css(".clear-btn")
        expect(page).to have_content("Clear all")
      end

      it "hides clear all button when no filters are applied" do
        visit "/cm_admin/demo_forms"

        expect(page).to have_css(".clear-btn.hidden", visible: :all)
      end

      it "removes filters when visiting with clear_filters param" do
        visit "/cm_admin/demo_forms?clear_filters=true"

        expect(page).to have_css(".clear-btn.hidden", visible: :all)
      end

      it "clears all filters when clear all button is clicked" do
        visit "/cm_admin/demo_forms?filters[search]=Alpha"

        expect(page).to have_content("Alpha Record")

        find(".clear-btn").click

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Clear all", wait: 5)
      end
    end

    context "empty filter handling" do
      it "returns all records when search filter is empty" do
        visit "/cm_admin/demo_forms?filters[search]="

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Beta Record")
        expect(page).to have_content("Gamma Record")
      end

      it "handles invalid filter params gracefully" do
        visit "/cm_admin/demo_forms?filters[invalid_type]=test"

        expect(page).to have_content("Demo Form")
      end
    end
  end

  context "with filter_with (UserForm)" do
    let!(:alpha_form) do
      FactoryBot.create(:user_form, name: 'Alpha Record', status: :published, age: 25,
                                    email: 'alpha@example.com',
                                    user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end
    let!(:beta_form) do
      FactoryBot.create(:user_form, name: 'Beta Record', status: :draft, age: 70,
                                    email: 'beta@example.com',
                                    user: other_user, created_at: 1.year.ago, updated_at: 1.year.ago)
    end
    let!(:gamma_form) do
      FactoryBot.create(:user_form, name: 'Gamma Record', status: :rejected, age: 40,
                                    email: 'gamma@example.com',
                                    user: user, created_at: 1.day.ago, updated_at: 1.day.ago)
    end

    context "search filter (custom scope)" do
      it "filters using custom search scope via URL" do
        visit "/cm_admin/user_forms?filters[search]=Alpha"

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
        expect(page).not_to have_content("Gamma Record")
      end

      it "returns no results for non-matching search via custom scope" do
        visit "/cm_admin/user_forms?filters[search]=NonExistentXYZ"

        expect(page).to have_content("0 user forms found")
      end
    end

    context "multi_select filter (custom scope)" do
      it "filters single value via custom scope" do
        visit "/cm_admin/user_forms?filters[multi_select][status][]=draft"

        expect(page).to have_content("Beta Record")
        expect(page).not_to have_content("Alpha Record")
        expect(page).not_to have_content("Gamma Record")
      end

      it "filters multiple values via custom scope" do
        visit "/cm_admin/user_forms?filters[multi_select][status][]=draft&filters[multi_select][status][]=rejected"

        expect(page).to have_content("Beta Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Alpha Record")
      end
    end

    context "single_select filter (custom scope)" do
      it "filters using custom scope via URL" do
        visit "/cm_admin/user_forms?filters[single_select][user_id]=#{user.id}"

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Beta Record")
      end
    end

    context 'string filter (custom scope)' do
      it 'filters using custom string scope via URL' do
        visit '/cm_admin/user_forms?filters[string][email]=alpha'

        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
        expect(page).not_to have_content('Gamma Record')
      end
    end

    context 'range filter (custom scope)' do
      it 'filters using custom age range scope via URL' do
        visit '/cm_admin/user_forms?filters[range][age]=20+to+30'

        expect(page).to have_content("Alpha Record")
        expect(page).not_to have_content("Beta Record")
        expect(page).not_to have_content("Gamma Record")
      end

      it "handles partial range using custom scope" do
        visit "/cm_admin/user_forms?filters[range][age]=30+to+"

        expect(page).not_to have_content("Alpha Record")
        expect(page).to have_content("Beta Record")
        expect(page).to have_content("Gamma Record")
      end
    end

    context "date filter (custom scope)" do
      it "filters using custom created_at scope via URL" do
        visit "/cm_admin/user_forms?filters[date][created_at]=#{from_date}+to+#{to_date}"

        expect(page).to have_content("Alpha Record")
        expect(page).to have_content("Gamma Record")
        expect(page).not_to have_content("Beta Record")
      end
    end
  end
end
