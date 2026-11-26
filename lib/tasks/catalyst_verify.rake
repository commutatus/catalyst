namespace :catalyst do
  desc "Check that every catalyst block only references attributes, scopes, helpers and partials that exist"
  task verify: :environment do
    require "catalyst/testing"

    issues = Catalyst::Testing.verify_all(probe: ENV["PROBE"] != "0")
    puts issues
    puts "#{Catalyst::Testing.models.size} models checked, #{issues.size} issue(s)"
    exit 1 if issues.any?
  end
end
