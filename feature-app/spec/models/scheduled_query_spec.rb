require "rails_helper"

RSpec.describe Catalyst::ScheduledQuery do
  include ActiveSupport::Testing::TimeHelpers

  def list_step(tool = "demo_form_list") = [{"tool" => tool, "arguments" => {}}]

  describe "validations" do
    it "requires name, steps and cron_string" do
      query = described_class.new(status: :active)

      expect(query).not_to be_valid
      expect(query.errors).to include(:name, :cron_string, :steps)
    end

    it "requires a unique name" do
      described_class.create!(name: "Daily check", steps: list_step, cron_string: "0 9 * * *")
      duplicate = described_class.new(name: "Daily check", steps: list_step, cron_string: "0 9 * * *")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:name]).to include("has already been taken")
    end

    it "accepts read-only tools, file_export_create and send_email" do
      %w[demo_form_list demo_form_get demo_form_aggregate file_export_create send_email].each do |tool|
        expect(described_class.new(name: "Q #{tool}", steps: list_step(tool), cron_string: "0 9 * * *")).to be_valid
      end
    end

    it "rejects other write tools, naming the step" do
      query = described_class.new(name: "Write check", steps: list_step + list_step("demo_form_create"), cron_string: "0 9 * * *")

      expect(query).not_to be_valid
      expect(query.errors[:base].first).to start_with("Step 2 must be a read-only tool")
    end

    it "rejects malformed steps" do
      too_many = list_step * (described_class::MAX_STEPS + 1)
      [too_many, [{"arguments" => {}}], [{"tool" => "demo_form_list", "arguments" => "x"}]].each do |steps|
        expect(described_class.new(name: "Bad", steps:, cron_string: "0 9 * * *")).not_to be_valid
      end
    end
  end

  describe "#steps_json" do
    it "round-trips steps through a JSON string" do
      query = described_class.new(status: :active)
      query.steps_json = '[{"tool": "demo_form_list", "arguments": {"per_page": 5}}]'

      expect(query.steps).to eq([{"tool" => "demo_form_list", "arguments" => {"per_page" => 5}}])
      expect(JSON.parse(query.steps_json)).to eq(query.steps)
    end

    it "rejects invalid JSON" do
      query = described_class.new(name: "Bad", cron_string: "0 9 * * *")
      query.steps_json = "[not json"

      expect(query).not_to be_valid
      expect(query.errors[:steps]).to include("must be valid JSON")
    end
  end

  describe "#tool_names" do
    it "joins the step tools in order" do
      query = described_class.new(steps: list_step("user_list") + list_step("send_email"))

      expect(query.tool_names).to eq("user_list → send_email")
    end
  end

  describe "#formatted_cron_string" do
    it "expands predefined cron aliases" do
      expect(described_class.new(cron_string: "@daily").formatted_cron_string).to eq("0 0 * * *")
    end

    it "passes through raw cron expressions" do
      expect(described_class.new(cron_string: "0 9 * * 1-5").formatted_cron_string).to eq("0 9 * * 1-5")
    end
  end

  describe "#next_run_at" do
    it "returns the next scheduled run in the app time zone" do
      travel_to(Time.zone.local(2026, 12, 9, 10, 0, 0)) do
        query = described_class.new(cron_string: "0 9 * * *", status: :active)

        expect(query.next_run_at).to eq(Time.zone.local(2026, 12, 10, 9, 0, 0))
      end
    end

    it "returns nil for disabled queries" do
      query = described_class.new(cron_string: "0 9 * * *", status: :disabled)

      expect(query.next_run_at).to be_nil
    end

    it "returns nil for invalid cron strings" do
      expect(described_class.new(cron_string: "not a cron").next_run_at).to be_nil
    end
  end

  describe "#cron_description" do
    it "describes a daily schedule with its timezone" do
      expect(described_class.new(cron_string: "0 9 * * *").cron_description).to eq("Every day at 09:00 UTC")
    end

    it "describes a weekly schedule with its timezone" do
      expect(described_class.new(cron_string: "0 8 * * 1").cron_description).to eq("Every Monday at 08:00 UTC")
    end

    it "describes multiple weekdays" do
      expect(described_class.new(cron_string: "0 9 * * 1-5").cron_description)
        .to eq("Every Monday, Tuesday, Wednesday, Thursday, Friday at 09:00 UTC")
    end

    it "describes a monthly schedule" do
      expect(described_class.new(cron_string: "0 9 1 * *").cron_description).to eq("Every month on the 1st at 09:00 UTC")
    end

    it "describes an hourly schedule" do
      expect(described_class.new(cron_string: "@hourly").cron_description).to eq("Every hour")
    end

    it "describes an every-five-minutes schedule" do
      expect(described_class.new(cron_string: "*/5 * * * *").cron_description).to eq("Every 5 minutes")
    end

    it "returns nil for invalid cron strings" do
      expect(described_class.new(cron_string: "not a cron").cron_description).to be_nil
    end
  end

  describe "scheduling" do
    around do |example|
      Sidekiq::Cron::Job.destroy_all!
      example.run
    ensure
      Sidekiq::Cron::Job.destroy_all!
    end

    it "registers a per-query Sidekiq cron job on save" do
      query = described_class.create!(name: "Daily check", steps: list_step, cron_string: "0 9 * * *")

      job = Sidekiq::Cron::Job.find("Daily check")
      expect(job).to be_present
      expect(job.cron).to eq("0 9 * * *")
      expect(job.klass).to eq("ScheduledQueryRunJob")
      expect(job.args).to eq([query.id])
    end

    it "disables the cron job for disabled queries" do
      query = described_class.create!(name: "Daily check", steps: list_step, cron_string: "0 9 * * *")
      query.update!(status: :disabled)

      expect(Sidekiq::Cron::Job.find("Daily check").status).to eq("disabled")
    end

    it "removes the cron job on destroy" do
      query = described_class.create!(name: "Daily check", steps: list_step, cron_string: "0 9 * * *")
      query.destroy

      expect(Sidekiq::Cron::Job.find("Daily check")).to be_nil
    end
  end

  describe "admin configuration" do
    let(:ct_model) { Catalyst.config.catalyst_models.find { |model| model.ar_model == described_class } }

    it "defaults the index to Last Run At descending" do
      default_sort = ct_model.sort_columns.find(&:configured_as_default?)

      expect(default_sort.column).to eq("last_run_at")
      expect(default_sort.default_direction).to eq("desc")
    end

    it "exposes list, get, create and update to MCP" do
      expect(ct_model.available_mcp_actions).to eq(%i[list get create update])
    end

    it "declares the logs tab on the show page" do
      expect(ct_model.available_fields[:ct_scheduled_query_logs]).to be_present
    end
  end
end
