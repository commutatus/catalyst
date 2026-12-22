require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::GetTool do
  include_context "with open MCP access"

  let(:demo_form) { FactoryBot.create(:demo_form, name: "Quarterly plan", age: 33) }

  it "returns the record's declared fields" do
    result = call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)

    expect(result).to include("id" => demo_form.id, "name" => "Quarterly plan", "age" => 33)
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

  it "reports a missing record without exposing query details" do
    expect(call_mcp_tool("demo_form", "get", id: "0")).to eq("error" => "Record not found", "message" => "Record not found")
  end

  it "returns a generic message instead of the exception text for unexpected errors" do
    allow(Catalyst::Authorization).to receive(:policy_scope).and_raise(ActiveRecord::StatementInvalid, "PG::UndefinedTable: SELECT secret")
    result = call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)

    expect(result).to eq("error" => "InternalError", "message" => "Something went wrong")
  end

  it "reports a record the user may not view" do
    allow(Catalyst::Authorization).to receive(:authorize!).and_raise(Catalyst::NotAuthorizedError)

    expect(call_mcp_tool("demo_form", "get", id: demo_form.id.to_s)["error"]).to eq("Forbidden")
  end
end

RSpec.describe Catalyst::Mcp::Tools::Models::GetTool, "permissions" do
  let!(:leave_request) { FactoryBot.create(:leave_request) }
  let(:tool) { described_class.build(Catalyst::Model.find_by(name: "LeaveRequest"), LeaveRequest) }

  def get_as(permissions, record)
    user = record.user
    user.update_columns(ct_role_id: Catalyst::Testing::Roles.build(LeaveRequest => permissions).id)
    allow(Current).to receive(:user).and_return(User.find(user.id))
    JSON.parse(tool.call(id: record.id.to_s).content.first[:text])
  end

  it "reads a record with the show permission alone" do
    expect(get_as(%i[show], leave_request)["id"]).to eq(leave_request.id)
  end

  it "uses the show scope rather than a wider index scope" do
    other = FactoryBot.create(:leave_request)
    get_as({index: :all, show: :user_only}, leave_request)

    expect(JSON.parse(tool.call(id: other.id.to_s).content.first[:text])["error"]).to eq("Record not found")
  end

  it "doesn't return a record to a role with only index" do
    expect(get_as(%i[index], leave_request)).not_to have_key("id")
  end
end
