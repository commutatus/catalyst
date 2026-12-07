module WorkflowHelpers
  def report_definition(steps: nil, target_model: "DemoForm")
    {
      "target_model" => target_model,
      "steps" => steps || [
        {"kind" => "query", "filters" => {"status" => ["published"]}, "columns" => %w[name status]},
        {"kind" => "deliver", "channel" => "email"}
      ]
    }
  end

  def create_workflow(owner:, definition: report_definition, **attributes)
    Current.user = owner
    Catalyst::Workflow.create!(name: "Published forms", cron_string: "0 9 * * 4", time_zone: "Asia/Kolkata",
      definition_json: definition.to_json, **attributes)
  ensure
    Current.user = nil
  end
end

RSpec.shared_context "with workflow access" do
  include WorkflowHelpers

  let(:owner) { FactoryBot.create(:user) }

  before do
    truncate_tables!("demo_forms")
    allow(Catalyst::Authorization).to receive(:policy_scope) { |name, _action, relation = nil, **| (relation || name.constantize).all }
    allow(Catalyst::Authorization).to receive(:authorize!)
    allow(Catalyst::Authorization).to receive(:allowed?).and_return(true)
    allow(Catalyst::WorkflowRunWorker).to receive(:perform_async)
    allow(Catalyst).to receive(:send_email)
  end
end
