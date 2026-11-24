require_relative "../cm_admin_css_bundler"

namespace :cm_admin do
  namespace :scss do
    desc "Build CM Admin CSS with Sass"
    task build: :environment do
      CmAdmin.apply_deferred_configuration!
      CmAdminCssBundler.run_npm!("build:css", env: {"BUILD_COMMAND" => CmAdminCssBundler.sass_build_command})
    end

    desc "Watch CM Admin CSS with Sass"
    task watch: :environment do
      CmAdmin.apply_deferred_configuration!
      CmAdminCssBundler.run_npm!("watch:css", env: {"BUILD_COMMAND" => CmAdminCssBundler.sass_build_command})
    end
  end
end

Rake::Task["assets:precompile"].enhance(["cm_admin:scss:build"]) if Rake::Task.task_defined?("assets:precompile")
Rake::Task["test:prepare"].enhance(["cm_admin:scss:build"]) if Rake::Task.task_defined?("test:prepare")
