require "rails_helper"

RSpec.describe Catalyst::ScheduledQuery::WorkflowDiagram do
  def args(steps: [{"tool" => "demo_form_list", "arguments" => {}}], **attributes)
    described_class.new(FactoryBot.build(:ct_scheduled_query, status: :active, steps:, **attributes)).to_component_args
  end

  def titles(**) = args(**)[:steps].pluck(:title)

  it "describes the schedule, the tool and the output in plain language" do
    expect(titles(cron_string: "0 9 * * *")).to eq(["Every day at 09:00 UTC", "Demo forms", "Saves the results"])
  end

  it "summarises filters, sort and page size under the step" do
    steps = [{"tool" => "demo_form_list", "arguments" => {"filters" => {"status" => "overdue"}, "sort_column" => "created_at",
                                                          "sort_direction" => "desc", "per_page" => 10}}]

    expect(args(steps:)[:steps][1][:subtitle])
      .to eq(["Gets the list", "Status: overdue", "Sorted by created at, descending", "Up to 10"])
  end

  it "draws one box per step and ends at the email" do
    creator = Catalyst::Testing.create_user
    steps = [{"tool" => "demo_form_list", "arguments" => {}},
      {"tool" => "send_email", "arguments" => {"subject" => "{{steps.1.pagination.total_count}} forms", "cc" => ["ops@example.com"]}}]

    expect(args(steps:, created_by: creator)[:steps].last).to include(
      title: "Sends an email", subtitle: ["“[total count] forms”", "To #{creator.email}", "Copy to ops@example.com"]
    )
    expect(titles(steps:)).not_to include("Saves the results")
  end

  it "describes export steps as an Excel file emailed to the creator" do
    steps = [{"tool" => "file_export_create", "arguments" => {"associated_model_name" => "DemoForm"}}]

    expect(args(steps:)[:steps][1]).to include(title: "Demo forms", subtitle: ["Emails an Excel file to the query owner"])
  end

  it "mutes the trigger and stops the animation for paused queries" do
    result = described_class.new(FactoryBot.build(:ct_scheduled_query, status: :disabled)).to_component_args

    expect(result[:animated]).to be(false)
    expect(result[:steps].first).to include(tone: :muted, subtitle: "Paused")
  end

  it "uses a custom workflow as the source, led by the schedule" do
    result = args(workflow: "flowchart LR\nA[Lists newest users] --> B[Emails the list]")

    expect(result[:source]).to include("A[Lists newest users]")
    expect(result[:steps].size).to eq(1)
  end

  it "builds valid Flowchart component arguments" do
    expect { Catalyst::UI::Flowchart::Component.new(**args) }.not_to raise_error
  end
end
