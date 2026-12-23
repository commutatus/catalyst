namespace :catalyst do
  desc "Load the seed into an empty test database, then run the Catalyst checks and the app's specs"
  task :test do
    # DATABASE_URL applies to the current environment, so the database check needs the test environment.
    exec({"RAILS_ENV" => "test"}, RbConfig.ruby, Rails.root.join("bin/rails").to_s, "catalyst:test") unless Rails.env.test?

    require "active_record"
    require "catalyst/testing/host_app_run"

    exit 1 if Catalyst::Testing::HostAppRun.new.run.any?
  end
end
