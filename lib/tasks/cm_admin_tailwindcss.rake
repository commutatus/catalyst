namespace :cm_admin do
  namespace :tailwindcss do
    desc "Build cm-admin Tailwind CSS"
    task build: :environment do
      require "tailwindcss/ruby"

      engine_root = CmAdmin::Engine.root
      input = engine_root.join("app/assets/tailwind/cm_admin/application.css")
      output = Rails.root.join("app/assets/builds/tailwind/cm_admin.css")

      FileUtils.mkdir_p(output.dirname)

      args = [Tailwindcss::Ruby.executable, "-i", input.to_s, "-o", output.to_s, "--minify"]
      system(*args) || abort("cm-admin: Tailwind CSS build failed")
    end

    desc "Watch and rebuild cm-admin Tailwind CSS on file changes"
    task watch: :environment do
      require "tailwindcss/ruby"

      engine_root = CmAdmin::Engine.root
      input = engine_root.join("app/assets/tailwind/cm_admin/application.css")
      output = Rails.root.join("app/assets/builds/tailwind/cm_admin.css")

      FileUtils.mkdir_p(output.dirname)

      args = [Tailwindcss::Ruby.executable, "-i", input.to_s, "-o", output.to_s, "--watch"]
      system(*args)
    end
  end
end

Rake::Task["assets:precompile"].enhance(["cm_admin:tailwindcss:build"]) if Rake::Task.task_defined?("assets:precompile")
