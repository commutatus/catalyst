require "rails_helper"

RSpec.describe CmAdmin::Mcp::Tools::Models::GetTool do
  include_context "with open MCP access"

  let(:demo_form) { FactoryBot.create(:demo_form, name: "Quarterly plan", age: 33) }

  it "returns the record's declared fields" do
    result = call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)

    expect(result).to include("id" => demo_form.id, "name" => "Quarterly plan", "age" => 33)
  end

  it "includes nested_fields" do
    expect(call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)).to have_key("nested_fields")
  end

  describe "formatted_id" do
    let!(:formatted) { FactoryBot.create(:demo_form, formatted_id: "DF-7") }

    it "finds a record by its formatted_id" do
      expect(call_mcp_tool("demo_form", "get", id: "DF-7")["id"]).to eq(formatted.id)
    end

    it "still finds a record by its numeric id" do
      expect(call_mcp_tool("demo_form", "get", id: formatted.id.to_s)["id"]).to eq(formatted.id)
    end

    it "treats a numeric id as a primary key even if another record's formatted_id matches it" do
      FactoryBot.create(:demo_form, formatted_id: formatted.id.to_s)

      expect(call_mcp_tool("demo_form", "get", id: formatted.id.to_s)["id"]).to eq(formatted.id)
    end

    it "reports an unknown formatted_id" do
      expect(call_mcp_tool("demo_form", "get", id: "DF-99")["error"]).to eq("Record not found")
    end
  end

  it "reports a missing record" do
    result = call_mcp_tool("demo_form", "get", id: "0")

    expect(result["error"]).to eq("Record not found")
  end

  it "does not expose query details when a record is missing" do
    result = call_mcp_tool("demo_form", "get", id: "0")

    expect(result["message"]).to eq("Record not found")
  end

  it "returns a generic message instead of the exception text for unexpected errors" do
    allow(CmAdmin::Mcp::Authorization).to receive(:policy_scope).and_raise(ActiveRecord::StatementInvalid, "PG::UndefinedTable: SELECT secret")
    result = call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)

    expect(result).to eq("error" => "InternalError", "message" => "Something went wrong")
  end

  it "reports a record the user may not view" do
    allow(CmAdmin::Mcp::Authorization).to receive(:authorize!).and_raise(Pundit::NotAuthorizedError)

    expect(call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)["error"]).to eq("Forbidden")
  end
end
