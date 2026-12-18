require "rails_helper"

# CI doesn't run Redis, so these specs stub the sidekiq-cron calls that reach it.
RSpec.describe Catalyst::CronNamespace do
  let(:cron_job) { Catalyst::CronJob.new(name: "nightly", cron_string: "@daily", command: "true", status: :active) }

  def stored_job(name) = instance_double(Sidekiq::Cron::Job, name:, destroy: true)

  it "leaves the host app's default namespace alone" do
    expect(Sidekiq::Cron.configuration.default_namespace).to eq("default")
    expect(Sidekiq::Cron::Namespace.all).to include("default", described_class::NAME)
  end

  it "keeps Catalyst's jobs in their own namespace" do
    created = nil
    allow(Sidekiq::Cron::Job).to receive(:create) { |args| created = Sidekiq::Cron::Job.new(args.merge(fetch_missing_args: false)) }

    cron_job.create_job

    expect(created.namespace).to eq(described_class::NAME)
  end

  it "finds jobs only in Catalyst's namespace" do
    job = instance_double(Sidekiq::Cron::Job, destroy: true, disable!: true, enqueue!: true)
    allow(Sidekiq::Cron::Job).to receive(:find).with("nightly", described_class::NAME).and_return(job)

    cron_job.remove_job
    cron_job.disable_job
    cron_job.execute_job

    expect(job).to have_received(:destroy)
    expect(job).to have_received(:disable!)
    expect(job).to have_received(:enqueue!)
  end

  it "clears only Catalyst's jobs" do
    job = stored_job("nightly")
    allow(Sidekiq::Cron::Job).to receive(:all).with(described_class::NAME).and_return([job])

    described_class.clear

    expect(job).to have_received(:destroy)
  end

  it "removes only jobs Catalyst no longer has" do
    current = stored_job("current")
    stale = stored_job("stale")
    allow(Sidekiq::Cron::Job).to receive(:all).with(described_class::NAME).and_return([current, stale])

    described_class.remove_stale_jobs(["current"])

    expect(stale).to have_received(:destroy)
    expect(current).not_to have_received(:destroy)
  end
end
