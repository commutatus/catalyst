require "rails_helper"

RSpec.describe Catalyst::Scheduling do
  describe ".schedule_dispatcher!" do
    it "registers one every-minute entry for the dispatcher" do
      allow(Sidekiq::Cron::Job).to receive(:create)

      described_class.schedule_dispatcher!

      expect(Sidekiq::Cron::Job).to have_received(:create).with(name: "catalyst_scheduler", cron: "* * * * *",
        class: "Catalyst::SchedulerDispatchWorker", queue: "ct_scheduler")
    end
  end

  describe ".remove_legacy_cron_entries!" do
    it "removes per-job CronJobWorker entries and keeps the others" do
      legacy = instance_double(Sidekiq::Cron::Job, klass: "CronJobWorker", destroy: true)
      other = instance_double(Sidekiq::Cron::Job, klass: "Catalyst::SchedulerDispatchWorker", destroy: true)
      allow(Sidekiq::Cron::Job).to receive(:all).and_return([legacy, other])

      described_class.remove_legacy_cron_entries!

      expect(legacy).to have_received(:destroy)
      expect(other).not_to have_received(:destroy)
    end
  end

  describe ".register" do
    it "adds a model name once" do
      described_class.register("Catalyst::CronJob")

      expect(described_class.schedulables.count("Catalyst::CronJob")).to eq(1)
    end
  end
end
