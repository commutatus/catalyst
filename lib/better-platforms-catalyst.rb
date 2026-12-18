require "catalyst"

# `plugins: - better-platforms-catalyst` requires this file before looking up
# `RuboCop::Cop::Catalyst::Plugin` — without the conditional require below it
# raises Plugin::LoadError (and this shim must never pull rubocop into a plain
# production boot).
require "rubocop-catalyst" if defined?(RuboCop::Version)
