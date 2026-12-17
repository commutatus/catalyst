require "rails_helper"

RSpec.describe "MCP resource schema" do
  include_context "with open MCP access"

  it "attaches the model's real columns, scopes and required attributes to results" do
    result = call_mcp_tool("demo_form", "list")

    expect(result["resource_schema"]).to include(
      "columns" => include("id" => "integer", "name" => "string", "status" => "integer"),
      "scopes" => include("all"),
      "required_for_create" => be_an(Array)
    )
  end

  it "leaves columns matched by filter_parameters out of the schema" do
    result = call_mcp_tool("demo_form", "list")

    expect(result["resource_schema"]["columns"]).not_to include("api_token")
  end

  it "keeps error responses free of the schema" do
    result = call_mcp_tool("demo_form", "get", id: "missing")

    expect(result).to eq("error" => "Record not found", "message" => "Record not found")
  end

  it "skips the schema for global tools without a model" do
    result = JSON.parse(Catalyst::Mcp::Tools::Global::ListModelsTool.call.content.first[:text])

    expect(result).not_to have_key("resource_schema")
  end
end
