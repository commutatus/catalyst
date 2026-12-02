require_relative "../catalyst/css_bundler"

namespace :catalyst do
  namespace :scss do
    desc "Build Catalyst CSS with Sass"
    task build: :environment do
      Catalyst.apply_deferred_configuration!
      Catalyst::CssBundler.run_npm!("build:css", env: {"BUILD_COMMAND" => Catalyst::CssBundler.sass_build_command})
    end

    desc "Watch Catalyst CSS with Sass"
    task watch: :environment do
      Catalyst.apply_deferred_configuration!
      Catalyst::CssBundler.run_npm!("watch:css", env: {"BUILD_COMMAND" => Catalyst::CssBundler.sass_build_command})
    end
  end
end

Rake::Task["assets:precompile"].enhance(["catalyst:scss:build"]) if Rake::Task.task_defined?("assets:precompile")
Rake::Task["test:prepare"].enhance(["catalyst:scss:build"]) if Rake::Task.task_defined?("test:prepare")
