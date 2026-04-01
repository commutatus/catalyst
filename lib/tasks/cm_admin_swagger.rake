namespace :cm_admin do
  desc 'Extend rswag PATTERN to include CM Admin gem integration specs'
  task :extend_swagger_pattern do
    next unless defined?(CmAdmin::Engine)

    # RSpec::Core::RakeTask spawns a NEW Ruby subprocess via `ruby spec_command`.
    # $LOAD_PATH changes in this (parent) process are NOT inherited by the child.
    # RUBYLIB IS inherited and Ruby reads it at startup to populate $LOAD_PATH,
    # ensuring swagger_formatter.rb can `require 'swagger_helper'` from spec/.
    host_spec_dir = Rails.root.join('spec').to_s
    gem_spec_dir  = CmAdmin::Engine.root.join('spec').to_s

    dirs = [host_spec_dir, gem_spec_dir]
    existing = ENV.fetch('RUBYLIB', '').split(':').reject(&:empty?)
    ENV['RUBYLIB'] = (dirs + existing).uniq.join(':')

    engine_specs = CmAdmin::Engine.root.join('spec', 'integration', '**', '*_spec.rb').to_s
    default_pattern = 'spec/requests/**/*_spec.rb,spec/api/**/*_spec.rb,spec/integration/**/*_spec.rb'
    ENV['PATTERN'] = [ENV.fetch('PATTERN', default_pattern), engine_specs].join(',')
  end
end

# Rake merges task definitions, so adding a prerequisite here works
# regardless of whether rswag:specs:swaggerize is defined before or after this file loads.
task 'rswag:specs:swaggerize' => 'cm_admin:extend_swagger_pattern'
