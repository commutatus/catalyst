require "rails_helper"

RSpec.describe Catalyst::Workflow do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with workflow access"

  it "does not offer the history action, whose page needs PaperTrail versions" do
    actions = Catalyst::Model.find_by(name: "Catalyst::Workflow").available_actions.map(&:name)

    expect(actions).not_to include("history")
  end

  it "records the creator as owner, the first version and the next run" do
    travel_to(Time.utc(2026, 12, 7, 0, 0)) do
      workflow = create_workflow(owner:)

      expect(workflow.owner).to eq(owner)
      expect(workflow.versions.map(&:number)).to eq([1])
      expect(workflow.current_version.definition).to eq(report_definition)
      expect(workflow.next_run_at).to eq(Time.utc(2026, 12, 10, 3, 30))
    end
  end

  it "creates a new version only when the definition changes" do
    workflow = create_workflow(owner:)
    Current.user = owner

    workflow.update!(definition_json: report_definition.to_json, name: "Renamed")
    expect(workflow.versions.count).to eq(1)

    changed = report_definition(steps: [{"kind" => "query"}, {"kind" => "deliver", "channel" => "email", "subject" => "Weekly"}])
    workflow.update!(definition_json: changed.to_json)
    expect(workflow.reload.versions.map(&:number)).to eq([2, 1])
    expect(workflow.current_version.number).to eq(2)
  ensure
    Current.user = nil
  end

  it "keeps versions read-only" do
    version = create_workflow(owner:).current_version

    expect { version.update!(definition: {}) }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end

  it "rejects invalid JSON and invalid steps" do
    Current.user = owner
    workflow = described_class.new(name: "Bad", cron_string: "0 9 * * 4", time_zone: "UTC", definition_json: "{nope")
    expect(workflow).not_to be_valid
    expect(workflow.errors[:definition_json].first).to start_with("is not valid JSON")

    workflow.definition_json = {target_model: "DemoForm", steps: [{kind: "deliver"}]}.to_json
    expect(workflow).not_to be_valid
    expect(workflow.errors[:definition_json]).to include("the first step must be a query")
  ensure
    Current.user = nil
  end

  it "only lets the owner change the schedule or steps" do
    workflow = create_workflow(owner:)
    Current.user = FactoryBot.create(:user)

    expect(workflow.update(cron_string: "0 10 * * 4")).to be(false)
    expect(workflow.errors[:base].first).to include("Only the owner")
    expect(workflow.reload.update(status: :paused)).to be(true)
  ensure
    Current.user = nil
  end

  it "skips missed runs when resumed" do
    workflow = create_workflow(owner:)
    workflow.pause!
    expect(workflow.next_run_at).to be_nil

    travel_to(1.month.from_now) do
      workflow.resume!
      expect(workflow.next_run_at).to be > Time.current
    end
  end

  it "pauses itself after repeated failures" do
    workflow = create_workflow(owner:)

    expect(Array.new(Catalyst::Workflows::AUTO_PAUSE_AFTER) { workflow.record_failure! }).to eq([false, false, true])
    expect(workflow.reload).to be_auto_paused
  end

  it "queues a manual run of the current version" do
    workflow = create_workflow(owner:)

    run = workflow.run_now!(triggered_by: owner)

    expect(run).to have_attributes(state: "queued", trigger: "manual", workflow_version: workflow.current_version, triggered_by_id: owner.id)
  end
end
