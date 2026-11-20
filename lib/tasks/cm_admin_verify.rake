namespace :cm_admin do
  desc "Check that every cm_admin block only references attributes, scopes, helpers and partials that exist"
  task verify: :environment do
    require "cm_admin/testing"

    issues = CmAdmin::Testing.verify_all(probe: ENV["PROBE"] != "0")
    puts issues
    puts "#{CmAdmin::Testing.models.size} models checked, #{issues.size} issue(s)"
    exit 1 if issues.any?
  end
end
