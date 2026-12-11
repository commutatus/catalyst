# frozen_string_literal: true

require "lint_roller"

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

        def rules(_context)
          LintRoller::Rules.new(
            type: :path,
            config_format: :rubocop,
            value: Pathname.new(__dir__).join("config/default.yml").realpath
          )
        end
      end
    end
  end
end
