namespace :leaves do
  desc "Auto-update leave request statuses based on start date"
  task update_statuses: :environment do
    LeaveRequest.auto_update_statuses!
  end
end
