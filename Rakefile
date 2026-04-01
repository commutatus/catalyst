require "bundler/gem_tasks"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

# rswag:specs:swaggerize — standalone swagger generation from the gem directory
begin
  gem_spec_dir = File.expand_path('spec', __dir__)
  $LOAD_PATH.unshift(gem_spec_dir) unless $LOAD_PATH.include?(gem_spec_dir)
  ENV['PATTERN'] ||= File.join(gem_spec_dir, 'integration/**/*_spec.rb')

  rswag_specs_gem = Gem::Specification.find_by_name('rswag-specs')
  load File.join(rswag_specs_gem.gem_dir, 'lib', 'tasks', 'rswag_specs_tasks.rake') if rswag_specs_gem
rescue Gem::MissingSpecError
  # rswag-specs not available
end

task default: :spec
