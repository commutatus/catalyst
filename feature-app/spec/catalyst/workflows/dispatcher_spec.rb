require "rails_helper"

RSpec.describe Catalyst::Workflows::Dispatcher do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with workflow access"

  it "books one run per due workflow and moves it to its next time" do
    workflow = create_workflow(owner:)
    due_at = workflow.next_run_at

    travel_to(due_at + 1.minute) do
      expect(described_class.call).to eq(1)
      expect(workflow.runs.sole).to have_attributes(scheduled_for: due_at, state: "queued", trigger: "schedule")
      expect(workflow.reload.next_run_at).to eq(due_at + 1.week)
      expect(Catalyst::WorkflowRunWorker).to have_received(:perform_async).with(workflow.runs.sole.id)
    end
  end

  it "skips runs missed during an outage instead of sending a backlog" do
    workflow = create_workflow(owner:)

    travel_to(workflow.next_run_at + 3.weeks) do
      described_class.call
      expect(workflow.runs.count).to eq(1)
      expect(workflow.reload.next_run_at).to be > Time.current
    end
  end

  it "never books the same scheduled time twice" do
    workflow = create_workflow(owner:)
    due_at = workflow.next_run_at
    workflow.runs.create!(workflow_version: workflow.current_version, scheduled_for: due_at)

    travel_to(due_at + 1.minute) { described_class.call }

    expect(workflow.runs.count).to eq(1)
  end

  it "ignores paused workflows" do
    workflow = create_workflow(owner:)
    workflow.pause!

    travel_to(1.month.from_now) { expect(described_class.call).to eq(0) }
  end

  it "fails runs stuck in running past the timeout and emails the owner" do
    workflow = create_workflow(owner:)
    run = workflow.runs.create!(workflow_version: workflow.current_version, scheduled_for: 2.hours.ago, state: :running,
      started_at: 2.hours.ago)

    described_class.call

    expect(run.reload).to be_failed
    expect(workflow.reload.failure_streak).to eq(1)
    expect(Catalyst).to have_received(:send_email).with(hash_including(to: owner.email, subject: "Workflow failed: #{workflow.name}"))
  end
end
