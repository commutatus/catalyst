namespace :catalyst do
  desc "Draft a factory or fabricator for every Catalyst model that has none, and list the ones that do not work"
  task :factories do
    # Building records runs the app's callbacks, so it only happens in the test environment.
    exec({"RAILS_ENV" => "test"}, RbConfig.ruby, Rails.root.join("bin/rails").to_s, "catalyst:factories") unless Rails.env.test?

    Rake::Task["environment"].invoke
    require "catalyst/testing/factory_setup"

    options = {all: ENV["ALL"] == "1", only: ENV["ONLY"].to_s.split(","), except: ENV["EXCEPT"].to_s.split(","), style: ENV["STYLE"]&.to_sym}.compact
    exit 1 if Catalyst::Testing::FactorySetup.new(**options).run.any?
  end
end
