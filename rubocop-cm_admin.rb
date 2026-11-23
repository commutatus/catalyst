# Lets `standardrb`/`rubocop` find the plugin when run without Bundler from the
# repo root: the loaders fall back to `Dir.pwd.join(require_path)` when
# "rubocop-cm_admin" isn't on the load path. Bundled/installed runs resolve
# lib/rubocop-cm_admin.rb directly and never reach this file.
require_relative "lib/rubocop-cm_admin"
