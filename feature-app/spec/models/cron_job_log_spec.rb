require "rails_helper"

RSpec.describe Catalyst::CronJobLog do
  include ActiveSupport::Testing::TimeHelpers

  describe "#duration" do
    let(:started_at) { Time.zone.local(2026, 11, 30, 10, 0, 0) }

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
    it "escapes HTML in the job's output" do
      log = described_class.new(execution_log: "Imported <b>Acme</b>\nDone")

      expect(log.format_log_output).to eq("<p>Imported &lt;b&gt;Acme&lt;/b&gt;</p><p>Done</p>")
    end
  end

  describe "admin configuration" do
    let(:log_model) { Catalyst.config.catalyst_models.find { |model| model.ar_model == described_class } }
    let(:cron_job_model) { Catalyst.config.catalyst_models.find { |model| model.ar_model == Catalyst::CronJob } }

    it "defaults the Logs index to Started At descending" do
      default_sort = log_model.sort_columns.find(&:configured_as_default?)

      expect(default_sort.column).to eq("started_at")
      expect(default_sort.default_direction).to eq("desc")
    end

    it "defaults the Cron Jobs index to Last Run At descending" do
      default_sort = cron_job_model.sort_columns.find(&:configured_as_default?)

      expect(default_sort.column).to eq("last_run_at")
      expect(default_sort.default_direction).to eq("desc")
    end

    it "declares Duration in the Logs index and Cron Job logs tab" do
      index_columns = log_model.available_fields[:index].map(&:field_name)
      logs_tab_columns = cron_job_model.available_fields[:ct_cron_job_logs].map(&:field_name)

      expect(index_columns).to include(:duration)
      expect(logs_tab_columns).to include(:duration)
    end
  end
end
