require "rails_helper"

RSpec.describe "Default filters", type: :request do
  let(:user) { catalyst_sign_in }
  let(:attributes) do
    {name: "Alpha match", status: :published, is_active: true, age: 25, created_at: 1.day.ago, user:}
  end
  let!(:match) { FactoryBot.create(factory, **attributes) }

  def chip_value(filter_name)
    chip = Nokogiri::HTML(response.body).css(".filter-chip").find do |node|
      node.at_css(".filter-name").text.strip == filter_name
    end
    chip&.at_css(".filter-chip-value")&.text&.strip
  end

  shared_examples "filters applied on page load" do
    # The record matches every other default, so only the filter under test can hide it.
    {
      search: {name: "Beta"},
      status: {status: :draft},
      is_active: {is_active: false},
      age: {age: 70},
      created_at: {created_at: 1.year.ago}
    }.each do |filter, overrides|
      it "applies the default #{filter} filter" do
        excluded = FactoryBot.create(factory, **attributes, **overrides)

        index = catalyst_index(model)

        expect(index).to include_records(match)
        expect(index).not_to list_records(excluded)
      end
    end

    it "shows each default value in its filter" do
      catalyst_index(model)

      search_input = Nokogiri::HTML(response.body).at_css('[data-filter-target="searchInput"]')
      expect(search_input["value"]).to eq("Alpha")
      expect(chip_value("Status")).to eq("Published")
      expect(chip_value("Is Active")).to eq("Active")
      expect(chip_value("Age")).to eq("18 to 30")
      dates = [7.days.ago.to_date, Date.today].map { |date| date.strftime(Catalyst.config.display_date_format) }
      expect(chip_value("Created At")).to eq(dates.join(" to "))
    end
  end

  context "without filter_with" do
    let(:model) { DemoFormDefault }
    let(:factory) { :demo_form_default }

    include_examples "filters applied on page load"
  end

  context "with filter_with" do
    let(:model) { DemoFormDefaultFilterWith }
    let(:factory) { :demo_form_default_filter_with }

    include_examples "filters applied on page load"
  end
end
