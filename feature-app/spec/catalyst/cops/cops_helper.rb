# CopHelper's before(:all) auto-integrates every loaded gem carrying
# `default_lint_roller_plugin` metadata — including catalyst itself, which
# `require`s the whole Rails engine. These specs load the cops directly, so
# the auto-integration is skipped by marking it done.
require "rubocop-catalyst"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

CopHelper.integrated_plugins = true
