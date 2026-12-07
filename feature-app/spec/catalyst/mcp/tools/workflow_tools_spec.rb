require "rails_helper"

RSpec.describe "MCP workflow tools" do
  include_context "with workflow access"

  def call_tool(tool_class, **args)
    Current.user = owner
    JSON.parse(tool_class.call(**args).content.first[:text])
  ensure
    Current.user = nil
  end

  describe Catalyst::Mcp::Tools::Global::WorkflowOptionsTool do
    it "describes the step kinds and the index filters, columns and sorts of the model" do
      result = call_tool(described_class, target_model: "DemoForm")

      expect(result["step_kinds"].keys).to eq(%w[query condition deliver])
      expect(result["filters"]).to include({"name" => "status", "type" => "multi_select", "helper_method" => "select_options_for_demo_form_status"})
      expect(result["columns"]).to include("name" => "Name")
    end

    it "is only listed for users who may create workflows" do
      expect(described_class.visible_to?(Set[["Catalyst::Workflow", "create"]])).to be(true)
      expect(described_class.visible_to?(Set[["DemoForm", "index"]])).to be(false)
    end
  end

  describe Catalyst::Mcp::Tools::Global::WorkflowPreviewTool do
    before { FactoryBot.create(:demo_form, :published, name: "Shown") }

    it "dry-runs the definition without saving or sending anything" do
      result = call_tool(described_class, name: "Published forms", cron_string: "0 9 * * 4", time_zone: "UTC",
        definition_json: report_definition.to_json)

      expect(result).to include("valid" => true, "total_count" => 1, "sample_rows" => [{"name" => "Shown", "status" => "published"}])
      expect(result["deliveries"]).to eq([{"channel" => "email", "to" => owner.email, "subject" => "Published forms", "rows_shown" => 1}])
      expect(result["next_runs"].size).to eq(3)
      expect(Catalyst::Workflow.count).to eq(0)
      expect(Catalyst).not_to have_received(:send_email)
    end

    it "returns validation errors instead of running" do
      result = call_tool(described_class, cron_string: "*/5 * * * *", time_zone: "UTC", definition_json: "{}")

      expect(result["valid"]).to be(false)
      expect(result["errors"]).to include(a_string_matching(/must not run more often/))
    end
  end
end
