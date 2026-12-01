require "rails_helper"

RSpec.describe "Filters - Functionality in the browser", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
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

    context "search filter" do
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

    context "advanced filters" do
      it "restores the multi-select summary after a Turbo navigation" do
        visit "/cm_admin/demo_forms"

        filters = Catalyst::Utils.encode_filter_params(
          advanced: [{
            filter_name: "status",
            filter_type: "multi_select",
            operator: "and",
            condition: "is",
            value: %w[draft published]
          }]
        )
        path = "/cm_admin/demo_forms?#{{filters:}.to_query}"
        page.evaluate_script("Turbo.visit(#{path.to_json})")

        expect(page).to have_css(".advanced-filters__toggle:not(.hidden)")
        expect(page.evaluate_script(<<~JS)).to be(true)
          window.bootstrap.Combobox.getInstance(
            document.querySelector("button[aria-label='Filter value']")
          ) !== null
        JS
        find(".advanced-filters__toggle").click

        expect(find("button[aria-label='Filter value']")).to have_text("2 selected")
      end
    end
  end
end
