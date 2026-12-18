require "rails_helper"

RSpec.describe Catalyst::CronJobs do
  include ActiveJob::TestHelper

  subject(:registry) { Catalyst::CronJobs.new }

  let(:recorder) { Class.new { def perform(*arguments) = arguments.empty? ? raise("no arguments") : Rails.cache.write("cron_job_spec", arguments) } }

  before do
    registry.register_rake("leaves:update_statuses", "reports:send[weekly, all]")
    stub_const("RecorderJob", recorder)
  end

  describe "#find" do
    [
      "leaves:update_statuses", "rake leaves:update_statuses", "bundle exec rake leaves:update_statuses", "bin/rails leaves:update_statuses",
      "RAILS_ENV=test bundle exec rake leaves:update_statuses", "bundle exec rake leaves:update_statuses RAILS_ENV=test"
    ].each do |command|
      it "matches #{command}" do
        expect(registry.find(command).key).to eq("leaves:update_statuses")
      end
    end

    it "matches a task with arguments only when they are the registered ones" do
      expect(registry.find('bundle exec rake "reports:send[weekly, all]"').key).to eq("reports:send[weekly, all]")
      expect(registry.find('bundle exec rake "reports:send[daily, all]"')).to be_nil
    end

    [
      nil, "", "id", "bundle exec rake db:drop", "bundle exec rake leaves:update_statuses; id", "bundle exec rake leaves:update_statuses;id",
      "bundle exec rake leaves:update_statuses && id", "bundle exec rake leaves:update_statuses\nid", "bundle exec rake leaves:update_statuses $(id)",
      "bundle exec rake -f /tmp/evil leaves:update_statuses", "RAILS_ENV=other bundle exec rake leaves:update_statuses",
      "RUBYOPT=-r/tmp/evil bundle exec rake leaves:update_statuses", "bin/rails runner 'leaves:update_statuses'", "bundle exec rake 'unclosed"
    ].each do |command|
      it "doesn't match #{command.inspect}" do
        expect(registry.find(command)).to be_nil
      end
    end

    %w[Catalyst::FormDraft CtFormDraft CmFormDraft].each do |model|
      it "matches the cleanup command that earlier migrations saved for #{model}" do
        command = %(bin/rails runner "#{model}.where('expiry_at <= ?', Time.current).destroy_all")

        expect(registry.find(command).class_name).to eq("Catalyst::FormDraftCleanupJob")
      end
    end
  end

  it "rejects a name that is not a rake task when it is registered" do
    ["-f /tmp/evil", "task; id", "two tasks", ""].each do |task|
      expect { registry.register_rake(task) }.to raise_error(ArgumentError, /not a rake task name/)
    end
  end

  describe "running an entry" do
    def run(key) = [].tap { |lines| registry.find!(key).run { |line| lines << line } }

    it "runs a job class with the arguments set in code" do
      registry.register(:recorder, RecorderJob, args: ["weekly"])
      allow(Rails.cache).to receive(:write)

      expect(run("recorder")).to eq(["Ran RecorderJob"])
      expect(Rails.cache).to have_received(:write).with("cron_job_spec", ["weekly"])
    end

    it "raises the error of an Active Job that would retry, without enqueuing a retry" do
      stub_const("RetryingJob", Class.new(ActiveJob::Base) {
        retry_on StandardError
        def perform = raise("provider is down")
      })
      registry.register(:retrying, "RetryingJob")

      expect { run("retrying") }.to raise_error("provider is down")
      expect(RetryingJob).not_to have_been_enqueued
    end

    it "still runs the rescue handlers of an Active Job" do
      stub_const("DiscardingJob", Class.new(ActiveJob::Base) {
        discard_on(ArgumentError) { Rails.cache.write("cron_job_spec", "discarded") }
        def perform = raise(ArgumentError)
      })
      registry.register(:discarding, "DiscardingJob")
      allow(Rails.cache).to receive(:write)

      expect(run("discarding")).to eq(["Ran DiscardingJob"])
      expect(Rails.cache).to have_received(:write).with("cron_job_spec", "discarded")
    end

    it "runs a rake task without a shell" do
      status = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:popen3).and_yield(StringIO.new, StringIO.new("done\n"), StringIO.new("slow\n"), double(value: status))

      expect(run("leaves:update_statuses")).to eq(["done", "ERROR: slow"])
      expect(Open3).to have_received(:popen3).with("bundle", "exec", "rake", "leaves:update_statuses", chdir: Rails.root.to_s)
    end

    it "raises for an unregistered command" do
      expect { run("id") }.to raise_error(Catalyst::CronJobs::UnregisteredJobError, /"id" is not a registered cron job/)
    end
  end

  it "cleans only expired form drafts" do
    expired, current = [1.day.ago, 1.day.from_now].map { |expiry_at| FactoryBot.create(:ct_form_draft).tap { |draft| draft.update!(expiry_at:) } }

    registry.find!(Catalyst::CronJobs::FORM_DRAFT_CLEANUP).run {}

    expect(Catalyst::FormDraft.where(id: [expired, current])).to eq([current])
  end

  describe Catalyst::Upgrade::CronJobReport do
    before { allow(Catalyst.config).to receive(:cron_jobs).and_return(registry) }

    def job(name, command, status = :active) = Catalyst::CronJob.new(name:, command:, status:)

    it "prints the setup that unregistered rake tasks need and lists the rest" do
      report = described_class.new([
        job("Leaves", "bundle exec rake leaves:update_statuses"), job("Invoices", "bundle exec rake invoices:remind"), job("Backup", "pg_dump app")
      ])

      expect(report.to_s).to include("1 cron job(s) registered, 2 not registered", 'config.cron_jobs.register_rake "invoices:remind"', "Backup: pg_dump app")
      expect(report).to be_blocked
    end

    it "doesn't block when only disabled jobs are unregistered" do
      expect(described_class.new([job("Old", "id", :disabled)])).not_to be_blocked
    end
  end
end
