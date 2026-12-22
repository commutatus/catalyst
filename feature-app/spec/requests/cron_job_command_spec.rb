require "rails_helper"

RSpec.describe "Cron job commands", type: :request do
  let(:proof) { Rails.root.join("tmp/cron_job_proof.txt") }
  let(:registry) { Catalyst::CronJobs.new }

  before do
    FileUtils.rm_f(proof)
    registry.register_rake("leaves:update_statuses")
    allow(Catalyst.config).to receive(:cron_jobs).and_return(registry)
    allow_any_instance_of(Catalyst::CronJob).to receive(:schedule_job)
    allow_any_instance_of(CronJobNotificationService).to receive(:send_cron_job_failure)
    catalyst_sign_in(role: catalyst_role(Catalyst::CronJob => %i[index show new edit]))
  end

  after { FileUtils.rm_f(proof) }

  def create_job(command)
    post "/catalyst/ct_cron_jobs", params: {ct_cron_job: {name: "Nightly", cron_string: "@daily", command:}}
  end

  ["id > tmp/cron_job_proof.txt", "bundle exec rake leaves:update_statuses; id > tmp/cron_job_proof.txt", "bundle exec rake db:drop"].each do |command|
    it "rejects #{command}" do
      expect { create_job(command) }.not_to change(Catalyst::CronJob, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  it "never runs a shell command that is already stored" do
    job = Catalyst::CronJob.new(name: "Stored", cron_string: "@daily", command: "id > #{proof}")
    job.save!(validate: false)

    CronJobWorker.new.perform(job.id)

    expect(proof).not_to exist
    expect(job.cron_job_logs.last).to be_failed
    expect(job.cron_job_logs.last.execution_log).to include("is not a registered cron job")
  end

  it "offers the registered jobs in the form and saves the chosen one" do
    get "/catalyst/ct_cron_jobs/new"
    expect(response.body).to include("leaves:update_statuses")
    expect(Nokogiri::HTML(response.body).css("input[type=text][name='ct_cron_job[command]']")).to be_empty

    create_job("leaves:update_statuses")
    expect(Catalyst::CronJob.last.command).to eq("leaves:update_statuses")
  end

  it "keeps the job of an existing rake command selected when it is edited" do
    job = Catalyst::CronJob.create!(name: "Existing", cron_string: "@daily", command: "bundle exec rake leaves:update_statuses")

    get "/catalyst/ct_cron_jobs/#{job.id}/edit"
    expect(response.body).to include("bundle exec rake leaves:update_statuses")

    patch "/catalyst/ct_cron_jobs/#{job.id}", params: {ct_cron_job: {command: "id"}}
    expect(job.reload.command).to eq("bundle exec rake leaves:update_statuses")
  end

  it "can still disable a job that is not registered" do
    job = Catalyst::CronJob.new(name: "Stored", cron_string: "@daily", command: "id", status: :active)
    job.save!(validate: false)

    expect { job.disabled! }.to change { job.reload.status }.to("disabled")
  end
end
