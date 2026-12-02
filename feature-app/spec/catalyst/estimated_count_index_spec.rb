# spec/system/estimated_count_index_spec.rb
require "rails_helper"

RSpec.describe "Estimated count on index pages", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before { DemoForm.delete_all }

  let!(:demo_forms) { FactoryBot.create_list(:demo_form, 3, user: user) }

  before do
    login_as(user)
    allow(Catalyst.config).to receive(:count_threshold).and_return(5)
  end

  context "when the planner estimate meets the threshold" do
    before do
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(60_000)
    end

    it "shows the estimate with a + suffix in the table total" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css(".table-total-count", text: "60,000+ demo forms found")
    end

    it "shows the estimate with a + suffix in the pagination bar" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css(".count-text", text: "out of 60,000+")
    end
  end

  context "when the planner estimate is below the threshold" do
    before do
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(2)
    end

    it "shows the exact count without a + suffix" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css(".table-total-count", text: "3 demo forms found")
      expect(page).to have_no_css(".table-total-count", text: "+")
      expect(page).to have_css(".count-text", text: "out of 3")
      expect(page).to have_no_css(".count-text", text: "+")
    end
  end

  context "when the planner has no estimate" do
    before do
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(nil)
    end

    it "falls back to the exact count" do
      visit "/catalyst/demo_forms"

      expect(page).to have_css(".table-total-count", text: "3 demo forms found")
      expect(page).to have_no_css(".table-total-count", text: "+")
    end
  end

  context "when count_threshold is disabled" do
    before do
      allow(Catalyst.config).to receive(:count_threshold).and_return(nil)
    end

    it "never asks for an estimate and shows the exact count" do
      expect_any_instance_of(ActiveRecord::Relation).not_to receive(:fast_count)

      visit "/catalyst/demo_forms"

      expect(page).to have_css(".table-total-count", text: "3 demo forms found")
    end
  end
end
