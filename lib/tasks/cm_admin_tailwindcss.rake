require_relative "../cm_admin_css_bundler"

namespace :cm_admin do
  namespace :tailwindcss do
    def self.tailwind_env
      input = File.join(CmAdminCssBundler.engine_root, "app/assets/tailwind/cm_admin/application.css")
      output = File.join(CmAdminCssBundler.output_dir, "cm_admin/tailwind.css")
      { "TW_INPUT" => input, "TW_OUTPUT" => output }
    end

    desc "Build CM Admin Tailwind CSS"
    task build: :environment do
      CmAdminCssBundler.run_npm!("build:tailwind", env: tailwind_env)
    end

    desc "Watch and rebuild CM Admin Tailwind CSS"
    task watch: :environment do
      CmAdminCssBundler.run_npm!("watch:tailwind", env: tailwind_env)
    end
  end
end

Rake::Task["assets:precompile"].enhance(["cm_admin:tailwindcss:build"]) if Rake::Task.task_defined?("assets:precompile")
