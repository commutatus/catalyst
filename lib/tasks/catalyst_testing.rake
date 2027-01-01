namespace :catalyst do
  # Both tasks build records, so they never run against another environment's database.
  rerun_in_test = ->(task) do
    exec({"RAILS_ENV" => "test"}, RbConfig.ruby, Rails.root.join("bin/rails").to_s, task.name) unless Rails.env.test?
  end

  desc "Load the seed into an empty test database, then run the Catalyst checks and the app's specs"
  task :test do |task|
    rerun_in_test.call(task)
    # The app itself isn't loaded here: each step boots it on its own.
    require "active_record"
    require "catalyst/testing/host_app_run"

    exit 1 if Catalyst::Testing::HostAppRun.new.run.any?
  end

  desc "Draft a factory or fabricator for every Catalyst model that has none, and list the ones that do not work"
  task :factories do |task|
    rerun_in_test.call(task)
    Rake::Task["environment"].invoke
    require "catalyst/testing/factory_setup"

    names = ->(variable) { ENV[variable].to_s.split(",") }
    options = {all: ENV["ALL"] == "1", only: names.call("ONLY"), except: names.call("EXCEPT"), style: ENV["STYLE"]&.to_sym}.compact
    exit 1 if Catalyst::Testing::FactorySetup.new(**options).run.any?
  end
end
