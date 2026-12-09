require "rails_helper"

RSpec.describe Catalyst::ScheduledQueryLog do
  include ActiveSupport::Testing::TimeHelpers

  describe "#duration" do
    let(:started_at) { Time.zone.local(2026, 12, 1, 10, 0, 0) }

    it "returns the elapsed time for a completed log" do
      log = described_class.new(started_at:, completed_at: started_at + 3_661.seconds, status: :success)

      expect(log.duration).to eq("01:01:01")
    end

    it "returns the elapsed time so far for a processing log" do
      travel_to(started_at + 3_661.seconds) do
        log = described_class.new(started_at:, status: :processing)

        expect(log.duration).to eq("01:01:01")
      end
    end

    it "returns no duration when the log has not started" do
      expect(described_class.new(status: :scheduled).duration).to be_nil
    end
  end

  describe "#format_log_output" do
    it "escapes each line so record data can't inject HTML" do
      log = described_class.new(execution_log: "Step 1\n<img src=x onerror=alert(1)>")

      expect(log.format_log_output).to eq("<p>Step 1</p><p>&lt;img src=x onerror=alert(1)&gt;</p>")
    end
  end

  describe "admin configuration" do
    let(:log_model) { Catalyst.config.catalyst_models.find { |model| model.ar_model == described_class } }
    let(:query_model) { Catalyst.config.catalyst_models.find { |model| model.ar_model == Catalyst::ScheduledQuery } }

    it "defaults the Logs index to Started At descending" do
      default_sort = log_model.sort_columns.find(&:configured_as_default?)

      expect(default_sort.column).to eq("started_at")
      expect(default_sort.default_direction).to eq("desc")
    end

    it "declares Duration in the Logs index and the query's logs tab" do
      index_columns = log_model.available_fields[:index].map(&:field_name)
      logs_tab_columns = query_model.available_fields[:ct_scheduled_query_logs].map(&:field_name)

      expect(index_columns).to include(:duration)
      expect(logs_tab_columns).to include(:duration)
    end
  end
end
