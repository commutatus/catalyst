# Used by bin/rails catalyst:test in apps that have no spec/rails_helper.rb. The command runs from the app's root.
ENV["RAILS_ENV"] ||= "test"
require File.expand_path("config/environment", Dir.pwd)
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "catalyst/testing/rspec"

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
end
