require_relative "../cm_admin_css_bundler"

namespace :cm_admin do
  namespace :scss do
    desc "Build CM Admin CSS with Sass"
    task build: :environment do
      CmAdminCssBundler.run_npm!("build:css", env: { "BUILD_COMMAND" => CmAdminCssBundler.sass_build_command })
    end

    desc "Watch CM Admin CSS with Sass"
    task watch: :environment do
      CmAdminCssBundler.run_npm!("watch:css", env: { "BUILD_COMMAND" => CmAdminCssBundler.sass_build_command })
    end
  end

  namespace :tailwindcss do
    desc "Build CM Admin Tailwind CSS"
    task build: :environment do
      CmAdminCssBundler.run_npm!("build:tailwind", env: CmAdminCssBundler.tailwind_build_command)
    end

    desc "Watch and rebuild CM Admin Tailwind CSS"
    task watch: :environment do
      CmAdminCssBundler.run_npm!("watch:tailwind", env: CmAdminCssBundler.tailwind_build_command)
    end
  end
end

if Rake::Task.task_defined?("assets:precompile")
  Rake::Task["assets:precompile"].enhance(["cm_admin:scss:build", "cm_admin:tailwindcss:build"])
end
