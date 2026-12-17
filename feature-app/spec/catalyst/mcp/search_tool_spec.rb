require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::SearchTool do
  include_context "with open MCP access"

  before { FactoryBot.create(:demo_form, name: "Quarterly review") }

  it "searches with the model's own search fields" do
    FactoryBot.create(:demo_form, name: "Expense report")

    result = call_mcp_tool("demo_form", "search", query: "quarterly")

    expect(result["count"]).to eq(1)
    expect(result["data"].map { |row| row["name"] }).to eq(["Quarterly review"])
  end

  it "requires a non-empty query" do
    result = call_mcp_tool("demo_form", "search", query: "  ")

    expect(result["error"]).to eq("ArgumentError")
    expect(result["message"]).to include("non-empty query")
  end

  it "caps the returned rows but reports the total matches" do
    3.times { |index| FactoryBot.create(:demo_form, name: "Planning session #{index}") }

    result = call_mcp_tool("demo_form", "search", query: "planning", limit: 2)

    expect(result["count"]).to eq(3)
    expect(result["data"].size).to eq(2)
  end

  it "is not built for models without a search filter" do
    ct_model = Catalyst::Model.find_by(name: "Billing::LineItem")

    expect(described_class.available_for?(ct_model)).to be(false)
  end
end
