# frozen_string_literal: true

require "rubocop"

# The cops rely on `each_ancestor(:any_block)` (rubocop-ast >= 1.38) and the
# lint_roller plugin path needs rubocop >= 1.72. On older versions every cop
# would silently report nothing, so make the floor loud.
if Gem::Version.new(RuboCop::Version::STRING) < Gem::Version.new("1.72")
  warn "rubocop-catalyst: RuboCop >= 1.72 required (found #{RuboCop::Version::STRING}); " \
       "Catalyst cops will not run correctly."
end

ast_version = Gem.loaded_specs["rubocop-ast"]&.version
if ast_version && ast_version < Gem::Version.new("1.38")
  warn "rubocop-catalyst: rubocop-ast >= 1.38 required (found #{ast_version}); " \
       "Catalyst cops will not run correctly."
end

require_relative "catalyst/dsl_constants"
require_relative "catalyst/title_case"
require_relative "rubocop/cop/catalyst"
require_relative "rubocop/catalyst/plugin"

# `require: rubocop-catalyst` can't auto-resolve the plugin (the feature name
# doesn't match the `better-platforms-catalyst` gem name), so keep injecting
# defaults for the legacy require path. The lint_roller plugin path supplies
# the same config via `rules`.
RuboCop::ConfigLoader.inject_defaults!(
  File.expand_path("rubocop/catalyst/config/default.yml", __dir__)
)
