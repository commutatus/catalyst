require "spec_helper"
require "catalyst/title_case"

RSpec.describe Catalyst::TitleCase do
  describe ".titleize" do
    {
      "Location details" => "Location Details",
      "Life in the Neighborhood" => "Life in the Neighborhood",
      "Life In The Neighborhood" => "Life in the Neighborhood",
      "the basics" => "The Basics",
      "Plan a" => "Plan A",
      "Api token" => "API Token",
      "Upload ids" => "Upload IDs",
      "ios settings" => "iOS Settings",
      "eBay listings" => "eBay Listings",
      "GST details (optional)" => "GST Details (Optional)",
      "Follow-up details" => "Follow-up Details",
      "Sales vs. returns" => "Sales vs. Returns",
      "Price (in INR)" => "Price (in INR)",
      "Discount in %" => "Discount In %",
      "Area (Sq Ft)" => "Area (sq ft)",
      "Weight in kg" => "Weight in kg",
      "Terms (of use)" => "Terms (of Use)",
      "Terms/conditions" => "Terms/Conditions",
      "2fa settings" => "2fa Settings"
    }.each do |title, expected|
      it "turns #{title.inspect} into #{expected.inspect}" do
        expect(described_class.titleize(title)).to eq(expected)
      end
    end

    it "applies extra acronyms" do
      expect(described_class.titleize("dre locations", acronyms: %w[DRE])).to eq("DRE Locations")
    end
  end

  describe ".fix_acronyms" do
    it "capitalizes acronyms without changing other words" do
      expect(described_class.fix_acronyms("Enter api token and url")).to eq("Enter API token and URL")
    end
  end
end
