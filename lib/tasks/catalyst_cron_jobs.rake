namespace :catalyst do
  desc "List the saved cron jobs and the config.cron_jobs setup they need; exits 1 when an active one would stop running"
  task cron_jobs: :environment do
    report = Catalyst::Upgrade::CronJobReport.new(Catalyst::CronJob.order(:name))
    puts report
    exit 1 if report.blocked?
  end
end
