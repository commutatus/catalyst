namespace :compensatory_leave_credits do
  desc "Lapse expired compensatory leave credits"
  task lapse_expired: :environment do
    CompensatoryLeaveCredit.auto_update_statuses!
  end
end
