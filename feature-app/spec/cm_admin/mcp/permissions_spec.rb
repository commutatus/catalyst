require "rails_helper"

RSpec.describe "MCP list and aggregate permissions" do
  include McpHelpers

  let(:role) { FactoryBot.create(:cm_role) }

  before do
    FactoryBot.create(:demo_form)
    allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, cm_role: role))
  end

  it "forbids a role without the index permission" do
    expect(call_mcp_tool("demo_form", "list")["error"]).to eq("Forbidden")
    expect(call_mcp_tool("demo_form", "aggregate", function: "count")["error"]).to eq("Forbidden")
  end

  it "allows a role with the index permission" do
    Catalyst::Permission.create!(cm_role: role, ar_model_name: "DemoForm", action_name: "index", scope_name: "all")

    expect(call_mcp_tool("demo_form", "list")["pagination"]["total_count"]).to be_positive
    expect(call_mcp_tool("demo_form", "aggregate", function: "count")["result"]).to be_positive
  end
end
