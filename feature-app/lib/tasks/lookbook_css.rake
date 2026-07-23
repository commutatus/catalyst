require 'cm_admin_css_bundler'

namespace :lookbook do
  desc 'Build Lookbook preview CSS'
  task build: :environment do
    previews_dir = Rails.root.join('app/previews')
    temp_dir = File.join(CmAdminCssBundler.engine_root, 'tmp')
    FileUtils.mkdir_p(temp_dir)

    temp_input = File.join(temp_dir, 'lookbook.css')
    output = Rails.root.join('app/assets/builds/cm_admin/lookbook.css')
    FileUtils.mkdir_p(File.dirname(output))

    relative_previews = Pathname.new(previews_dir).relative_path_from(Pathname.new(temp_dir)).to_s
    File.write(temp_input, [
      %(@import "../app/assets/tailwind/cm_admin/application.css";),
      %(@source "#{File.join(relative_previews, '**/*.html.erb')}";),
      ''
    ].join("\n"))

    CmAdminCssBundler.run_npm!('build:tailwind', env: { 'TW_INPUT' => temp_input, 'TW_OUTPUT' => output.to_s })
  end
end

Rake::Task['assets:precompile'].enhance(['lookbook:build']) if Rake::Task.task_defined?('assets:precompile')
