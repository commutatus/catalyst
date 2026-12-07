require "rails_helper"

RSpec.describe Catalyst::Workflows::Execution do
  include_context "with workflow access"

  let(:workflow) { create_workflow(owner:, definition:) }
  let(:definition) { report_definition }

  def run_workflow
    run = workflow.runs.create!(workflow_version: workflow.current_version, scheduled_for: Time.current)
    described_class.perform(run.id)
    run.reload
  end

  before do
    FactoryBot.create(:demo_form, :published, name: "Shown")
    FactoryBot.create(:demo_form, name: "Hidden draft")
  end

  it "emails the owner the matching records and records each step" do
    run = run_workflow

    expect(run).to be_succeeded
    expect(run.output_summary).to eq("1 DemoForm found, 1 delivered")
    expect(run.step_runs.map { |step| [step.kind, step.state] }).to eq([%w[query succeeded], %w[deliver succeeded]])
    expect(Catalyst).to have_received(:send_email).with(hash_including(to: owner.email, subject: "Published forms",
      partial_locals: {report: hash_including("total_count" => 1, "rows" => [hash_including("values" => {"name" => "Shown", "status" => "published"})])}))
    expect(workflow.reload.failure_streak).to eq(0)
  end

  it "executes only once when the job is delivered twice" do
    run = workflow.runs.create!(workflow_version: workflow.current_version, scheduled_for: Time.current)

    2.times { described_class.perform(run.id) }

    expect(Catalyst).to have_received(:send_email).once
  end

  context "with a condition that does not pass" do
    let(:definition) do
      report_definition(steps: [
        {"kind" => "query", "filters" => {"status" => ["archived"]}},
        {"kind" => "condition", "when" => "rows_present"},
        {"kind" => "deliver"}
      ])
    end

    it "skips the delivery and records the run as skipped" do
      run = run_workflow

      expect(run).to be_skipped
      expect(run.output_summary).to eq("Skipped: no records matched")
      expect(run.step_runs.map(&:state)).to eq(%w[succeeded succeeded skipped])
      expect(Catalyst).not_to have_received(:send_email)
    end
  end

  it "fails with a clear message when the owner lost access, and tells the owner once" do
    allow(Catalyst::Authorization).to receive(:authorize!).and_raise(Pundit::NotAuthorizedError)

    run = run_workflow

    expect(run).to be_failed
    expect(run.error_message).to eq("the owner is no longer allowed to read these records")
    expect(run.step_runs.first).to be_failed
    expect(Catalyst).to have_received(:send_email).with(hash_including(subject: "Workflow failed: Published forms"))
    expect(workflow.reload.failure_streak).to eq(1)
  end
end
