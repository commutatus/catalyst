require 'cm_admin_css_bundler'

namespace :lookbook do
  desc 'Build Lookbook preview CSS'
  task build: :environment do
    input = Rails.root.join('app/assets/stylesheets/lookbook.css')
    output = Rails.root.join('app/assets/builds/cm_admin/lookbook.css')
    CmAdminCssBundler.run_npm!('build:tailwind', env: { 'TW_INPUT' => input.to_s, 'TW_OUTPUT' => output.to_s })
  end
end

Rake::Task['assets:precompile'].enhance(['lookbook:build']) if Rake::Task.task_defined?('assets:precompile')
