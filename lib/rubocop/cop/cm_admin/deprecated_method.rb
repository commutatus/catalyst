# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Flags deprecated DSL methods. `cm_show_section` is a deprecated alias
      # of `cm_section`.
      #
      # @example
      #   # bad
      #   cm_show_section "Details" do
      #     field :title
      #   end
      #
      #   # good
      #   cm_section "Details" do
      #     field :title
      #   end
      class DeprecatedMethod < Base
        include Helpers
        extend AutoCorrector

        MSG = "`cm_show_section` is deprecated, use `cm_section`."

        RESTRICT_ON_SEND = %i[cm_show_section].freeze

        def on_send(node)
          return unless node.method?(:cm_show_section)
          return unless dsl_call?(node)

          add_offense(node.loc.selector) do |corrector|
            corrector.replace(node.loc.selector, "cm_section")
          end
        end
      end
    end
  end
end
