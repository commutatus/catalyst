# Adds Catalyst to a new or an existing Rails app, with sign-in, roles, an admin user and a Users page:
#   rails new myapp -d postgresql -m https://docs.catalyst.betterplatforms.net/template.rb
#   bin/rails app:template LOCATION=https://docs.catalyst.betterplatforms.net/template.rb

require "bundler"

def set_up_catalyst
  gemfile = File.read("Gemfile")
  catalyst_options = ENV["CATALYST_GEM_PATH"] ? {path: ENV["CATALYST_GEM_PATH"]} : {}
  gem "better-platforms-catalyst", **catalyst_options unless gemfile.include?("better-platforms-catalyst")
  gem "paper_trail" unless gemfile.include?("paper_trail")

  Bundler.with_unbundled_env { run "bundle install", abort_on_failure: true }
  rails_command "db:create", abort_on_failure: true
  rails_command "generate catalyst:setup #{ENV["CATALYST_SETUP_OPTIONS"]}".strip, abort_on_failure: true
end

# `rails new` installs importmap, Turbo and Stimulus after the bundle, and those must run before Catalyst is added.
if respond_to?(:after_bundle, true) && !File.exist?("Gemfile.lock")
  after_bundle { set_up_catalyst }
else
  set_up_catalyst
end
