require "rails_helper"

RSpec.describe Catalyst::ScheduledQueryExecutionService do
  let(:owner) { Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role) }

  before { ::Current.user = owner }

  after do
    ::Current.reset
    ::Catalyst::Current.reset
  end

  def create_query(tool_name: nil, arguments: {}, steps: nil, status: :active)
    FactoryBot.create(:ct_scheduled_query, steps: steps || [{"tool" => tool_name, "arguments" => arguments}], status:)
  end

  def last_log(query) = query.scheduled_query_logs.last

  describe "#call" do
    it "runs the saved tool as the query owner and records a success log" do
      query = create_query(tool_name: "demo_form_list", arguments: {"per_page" => 5})

      result = described_class.call(scheduled_query: query)

      expect(result).to include(success: true, errors: [])
      expect(last_log(query)).to have_attributes(status: "success", started_at: be_present, completed_at: be_present)
      expect(last_log(query).execution_log).to include("pagination")
      expect(query.reload.last_run_at).to be_present
    end

    it "records a failed log when the tool reports an error" do
      query = create_query(tool_name: "demo_form_get", arguments: {"id" => 999_999})

      result = described_class.call(scheduled_query: query)

      expect(result[:success]).to be(false)
      expect(last_log(query).status).to eq("failed")
      expect(last_log(query).execution_log).to include("Record not found")
    end

    it "fails when the tool is not available to the query owner" do
      query = create_query(tool_name: "no_such_tool_list")

      result = described_class.call(scheduled_query: query)

      expect(result[:errors].first).to include("no_such_tool_list")
      expect(last_log(query).status).to eq("failed")
    end

    it "fails when the stored tool is not read-only" do
      query = FactoryBot.build(:ct_scheduled_query, steps: [{"tool" => "demo_form_create"}], status: :active)
      query.save!(validate: false)

      result = described_class.call(scheduled_query: query)

      expect(result[:errors].first).to include("not read-only")
      expect(last_log(query).status).to eq("failed")
    end

    it "marks the log as failed when execution raises" do
      query = create_query(tool_name: "demo_form_list")
      allow(Catalyst::Mcp::Server).to receive(:build_tools!).and_raise("boom")

      result = described_class.call(scheduled_query: query)

      expect(result[:success]).to be(false)
      expect(last_log(query)).to have_attributes(status: "failed", execution_log: include("boom"))
    end

    it "does not run inactive queries" do
      query = create_query(tool_name: "demo_form_list", status: :disabled)

      result = described_class.call(scheduled_query: query)

      expect(result).to eq({success: false, errors: ["Scheduled query is not active"], log: nil})
      expect(query.scheduled_query_logs).to be_empty
    end

    it "never sends email unless a step is send_email" do
      allow(Catalyst).to receive(:send_email)

      described_class.call(scheduled_query: create_query(tool_name: "demo_form_list"))
      described_class.call(scheduled_query: create_query(tool_name: "demo_form_get", arguments: {"id" => 999_999}))

      expect(Catalyst).not_to have_received(:send_email)
    end
  end

  describe "chained steps" do
    before { allow(Catalyst).to receive(:send_email) }

    let(:email_step) do
      {"tool" => "send_email", "arguments" => {
        "subject" => "{{steps.1.pagination.total_count}} demo forms",
        "body" => "<p>First:</p>{{steps.1.data.0.name}}"
      }}
    end

    it "passes earlier results into later steps and logs every step" do
      FactoryBot.create(:demo_form, name: "<b>Ann</b>")
      query = create_query(steps: [
        {"tool" => "demo_form_list", "arguments" => {"filters" => {"name" => "<b>Ann</b>"}}}, email_step
      ])

      expect(described_class.call(scheduled_query: query)[:success]).to be(true)
      expect(Catalyst).to have_received(:send_email).with(hash_including(
        to: owner.email, subject: "1 demo forms", body: "<p>First:</p>&lt;b&gt;Ann&lt;/b&gt;"
      ))
      expect(last_log(query).execution_log).to include("Step 1 · demo_form_list", "Step 2 · send_email")
    end

    it "stops at the first failing step" do
      query = create_query(steps: [{"tool" => "demo_form_get", "arguments" => {"id" => 999_999}}, email_step])

      expect(described_class.call(scheduled_query: query)[:success]).to be(false)
      expect(last_log(query).execution_log).to include("Step 1 · demo_form_get failed:")
      expect(Catalyst).not_to have_received(:send_email)
    end

    it "fails when a placeholder points at a step that has not run" do
      query = create_query(steps: [{"tool" => "demo_form_list", "arguments" => {"per_page" => "{{steps.2.total}}"}}])

      described_class.call(scheduled_query: query)

      expect(last_log(query).execution_log).to include("{{steps.2.total}} refers to a step that has not run yet")
    end
  end

  describe "export queries" do
    it "runs file_export_create as the creator and logs the File Export" do
      query = create_query(tool_name: "file_export_create",
        arguments: {"associated_model_name" => "DemoForm", "sort_column" => "name", "sort_direction" => "desc"})

      expect(described_class.call(scheduled_query: query)[:success]).to be(true)

      file_export = Catalyst::FileExport.last
      expect(file_export).to have_attributes(associated_model_name: "DemoForm", exported_by: owner)
      expect(last_log(query).execution_log).to include(%("id": #{file_export.id}))
    end

    it "fails the run with the reason when the model cannot be exported" do
      query = create_query(tool_name: "file_export_create", arguments: {"associated_model_name" => "Catalyst::FileExport"})

      expect(described_class.call(scheduled_query: query)[:success]).to be(false)
      expect(Catalyst::FileExport.count).to eq(0)
      expect(last_log(query).execution_log).to include("cannot be exported")
    end

    it "does not export from list tools" do
      described_class.call(scheduled_query: create_query(tool_name: "demo_form_list"))

      expect(Catalyst::FileExport.count).to eq(0)
    end
  end
end
