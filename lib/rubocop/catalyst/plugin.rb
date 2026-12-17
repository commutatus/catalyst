# frozen_string_literal: true

require "lint_roller"
require "yaml"

require_relative "../../catalyst/dsl_constants"
require_relative "../../catalyst/version"
require_relative "../cop/catalyst"

module RuboCop
  module Cop
    module Catalyst
      # LintRoller plugin — lets `standard` and RuboCop >= 1.72 load the cops
      # via `plugins:` entries (the `require:` route still works on older setups).
      class Plugin < LintRoller::Plugin
        def about
          LintRoller::About.new(
            name: "rubocop-catalyst",
            version: ::Catalyst::VERSION,
            homepage: "https://github.com/commutatus/catalyst",
            description: "RuboCop cops for the catalyst model DSL."
          )
        end

        def supported?(context)
          context.engine == :rubocop
        end

        DEFAULT_CONFIG = Pathname.new(__dir__).join("config/default.yml").realpath

        # Standard's plugin config is first-in-wins, so host apps pass extra acronyms here instead of in `.rubocop.yml`.
        def rules(_context)
          acronyms = Array(@config["title_case_acronyms"])
          return LintRoller::Rules.new(type: :path, config_format: :rubocop, value: DEFAULT_CONFIG) if acronyms.empty?

          config = YAML.safe_load_file(DEFAULT_CONFIG)
          config["Catalyst/TitleCase"]["Acronyms"] = acronyms
          LintRoller::Rules.new(type: :object, config_format: :rubocop, value: config)
        end
      end
    end
  end
end
