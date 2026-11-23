# frozen_string_literal: true

require "lint_roller"

require_relative "../../cm_admin/dsl_constants"
require_relative "../../cm_admin/version"
require_relative "../cop/cm_admin"

module RuboCop
  module Cop
    module CmAdmin
      # LintRoller plugin — lets `standard` and RuboCop >= 1.72 load the cops
      # via `plugins:` entries (the `require:` route still works on older setups).
      class Plugin < LintRoller::Plugin
        def about
          LintRoller::About.new(
            name: "rubocop-cm_admin",
            version: ::CmAdmin::VERSION,
            homepage: "https://github.com/commutatus/cm-admin",
            description: "RuboCop cops for the cm_admin model DSL."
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
