RSpec.describe Catalyst::WorkflowEventCapture do
  it "defaults to disabled with no configured event fields" do
    config = Catalyst::Configuration.new

    expect(config.workflow_automation_enabled).to be(false)
    expect(config.workflow_event_fields).to eq({})
  end

  around do |example|
    enabled = Catalyst.config.workflow_automation_enabled
    fields = Catalyst.config.workflow_event_fields
    Catalyst.config.workflow_automation_enabled = true
    Catalyst.config.workflow_event_fields = {"Job" => [:status]}

    example.run
  ensure
    Catalyst.config.workflow_automation_enabled = enabled
    Catalyst.config.workflow_event_fields = fields
    Current.reset
  end

  it "records allowlisted scalar fields for create, update, and destroy" do
    job = Job.create!(title: "Listing", status: :draft)

    expect(Catalyst::WorkflowEvent.last).to have_attributes(
      event_type: "record.created",
      model_name: "Job",
      record_id: job.id.to_s,
      changes: {"status" => [nil, "draft"]}
    )

    job.update!(status: :open)
    expect(Catalyst::WorkflowEvent.last.changes).to eq("status" => ["draft", "open"])

    job.destroy!
    expect(Catalyst::WorkflowEvent.last).to have_attributes(
      event_type: "record.destroyed",
      changes: {"status" => ["open", nil]}
    )
  end

  it "does not record changes to fields outside the allowlist" do
    job = Job.create!(title: "Listing")
    event_count = Catalyst::WorkflowEvent.count

    job.update!(title: "Updated")

    expect(Catalyst::WorkflowEvent.count).to eq(event_count)
  end

  it "publishes explicit events through the same field allowlist" do
    result = Catalyst::WorkflowEventPublisher.new(
      model: Job,
      record_id: 42,
      event_type: "record.updated",
      changes: {"status" => ["draft", "open"], "title" => ["Before", "After"]}
    ).call

    expect(result[:success]).to be(true)
    expect(result[:event]).to have_attributes(
      model_name: "Job",
      record_id: "42",
      changes: {"status" => ["draft", "open"]}
    )
  end

  it "rolls back the event when its record transaction rolls back" do
    job = Job.create!(title: "Listing")
    event_count = Catalyst::WorkflowEvent.count

    Job.transaction(requires_new: true) do
      job.update!(status: :open)
      raise ActiveRecord::Rollback
    end

    expect(job.reload.status).to eq("draft")
    expect(Catalyst::WorkflowEvent.count).to eq(event_count)
  end

  it "does not capture events while workflow automation is disabled" do
    Catalyst.config.workflow_automation_enabled = false

    expect { Job.create!(title: "Listing") }.not_to change(Catalyst::WorkflowEvent, :count)
  end

  it "does not capture Catalyst-owned records" do
    expect do
      Catalyst::WorkflowEvent.create!(event_type: "record.created", model_name: "Job", record_id: "1")
    end.to change(Catalyst::WorkflowEvent, :count).by(1)
  end

  it "stores the current actor" do
    Current.user = create(:user)

    Job.create!(title: "Listing")

    expect(Catalyst::WorkflowEvent.last).to have_attributes(
      actor_type: "User",
      actor_id: Current.user.id.to_s
    )
  end
end
