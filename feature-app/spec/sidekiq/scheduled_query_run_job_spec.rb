require "rails_helper"

RSpec.describe ScheduledQueryRunJob do
  after do
    ::Current.reset
    ::Catalyst::Current.reset
  end

  it "delegates to the execution service" do
    query = Catalyst::ScheduledQuery.create!(
      name: "Daily check #{SecureRandom.hex(4)}",
      steps: [{"tool" => "demo_form_list", "arguments" => {}}],
      cron_string: "0 9 * * *"
    )
    result = {success: true, log: nil}
    allow(Catalyst::ScheduledQueryExecutionService).to receive(:call).and_return(result)

    described_class.new.perform(query.id)

    expect(Catalyst::ScheduledQueryExecutionService).to have_received(:call).with(scheduled_query: query)
  end

  it "is a no-op when the query no longer exists" do
    expect { described_class.new.perform(99_999_999) }.not_to raise_error
  end
end
