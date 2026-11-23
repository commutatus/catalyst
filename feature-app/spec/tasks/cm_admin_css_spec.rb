require "rails_helper"
require "rake"

RSpec.describe "catalyst:scss rake tasks" do
  before(:all) { Rails.application.load_tasks unless Rake::Task.task_defined?("catalyst:scss:build") }

  around do |example|
    prepared = Catalyst.instance_variable_get(:@configuration_prepared)
    deferred = Catalyst.deferred_configurations.dup
    layout_css_files = Catalyst.config.layout_css_files
    stylesheet_import_paths = Catalyst.config.stylesheet_import_paths
    example.run
  ensure
    Catalyst.instance_variable_set(:@configuration_prepared, prepared)
    Catalyst.deferred_configurations.replace(deferred)
    Catalyst.config.layout_css_files = layout_css_files
    Catalyst.config.stylesheet_import_paths = stylesheet_import_paths
  end

  before do
    Catalyst.instance_variable_set(:@configuration_prepared, false)
    Catalyst.configure do |config|
      config.layout_css_files = ["cm_errors.scss"]
      config.stylesheet_import_paths = ["/host/stylesheets"]
    end
    allow(Catalyst::CssBundler).to receive(:run_npm!)
  end

  %w[build watch].each do |task_name|
    it "#{task_name} applies the host's Catalyst.configure blocks before building" do
      Rake::Task["catalyst:scss:#{task_name}"].reenable
      Rake::Task["catalyst:scss:#{task_name}"].invoke

      expect(Catalyst::CssBundler).to have_received(:run_npm!).at_least(:once).with(
        "#{task_name}:css",
        env: {"BUILD_COMMAND" => a_string_including("cm_errors.css", "--load-path=/host/stylesheets")}
      )
    end
  end
end
