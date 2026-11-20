require "rails_helper"
require "rake"

RSpec.describe "cm_admin:scss rake tasks" do
  before(:all) { Rails.application.load_tasks unless Rake::Task.task_defined?("cm_admin:scss:build") }

  around do |example|
    prepared = CmAdmin.instance_variable_get(:@configuration_prepared)
    deferred = CmAdmin.deferred_configurations.dup
    layout_css_files = CmAdmin.config.layout_css_files
    stylesheet_import_paths = CmAdmin.config.stylesheet_import_paths
    example.run
  ensure
    CmAdmin.instance_variable_set(:@configuration_prepared, prepared)
    CmAdmin.deferred_configurations.replace(deferred)
    CmAdmin.config.layout_css_files = layout_css_files
    CmAdmin.config.stylesheet_import_paths = stylesheet_import_paths
  end

  before do
    CmAdmin.instance_variable_set(:@configuration_prepared, false)
    CmAdmin.configure do |config|
      config.layout_css_files = ["cm_errors.scss"]
      config.stylesheet_import_paths = ["/host/stylesheets"]
    end
    allow(CmAdminCssBundler).to receive(:run_npm!)
  end

  %w[build watch].each do |task_name|
    it "#{task_name} applies the host's CmAdmin.configure blocks before building" do
      Rake::Task["cm_admin:scss:#{task_name}"].reenable
      Rake::Task["cm_admin:scss:#{task_name}"].invoke

      expect(CmAdminCssBundler).to have_received(:run_npm!).at_least(:once).with(
        "#{task_name}:css",
        env: {"BUILD_COMMAND" => a_string_including("cm_errors.css", "--load-path=/host/stylesheets")}
      )
    end
  end
end
