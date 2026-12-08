# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Flags removed and deprecated DSL method names.
      #
      # `show_section` is a deprecated alias of `section`. The `cm_`-prefixed
      # names (`cm_index`, `cm_show`, ...) were removed in the Catalyst rename
      # and raise NoMethodError at boot.
      #
      # @example
      #   # bad
      #   cm_index do
      #     column :title
      #   end
      #   show_section "Details" do
      #     field :title
      #   end
      #
      #   # good
      #   index do
      #     column :title
      #   end
      #   section "Details" do
      #     field :title
      #   end
      class DeprecatedMethod < Base
        include Helpers
        extend AutoCorrector

        MSG_DEPRECATED = "`%<name>s` is deprecated, use `%<replacement>s`."
        MSG_REMOVED = "`%<name>s` was removed in Catalyst, use `%<replacement>s` — the old name raises NoMethodError at boot."

        RESTRICT_ON_SEND = (
          ::Catalyst::DslConstants::REMOVED_DSL_NAMES.keys +
          ::Catalyst::DslConstants::DEPRECATED_DSL_NAMES.keys
        ).freeze

        def on_send(node)
          # The removed entrypoint itself — `cm_admin do` wraps its own
          # subtree, so the inside-DSL check can't see it. Only autocorrect
          # the block form: a bare `cm_admin` call may be a user-defined
          # helper that needs a manual look.
          if node.method?(:cm_admin) && node.receiver.nil?
            entrypoint = node.parent&.any_block_type? && node.parent.send_node.equal?(node)
            if entrypoint
              add_offense(
                node.loc.selector,
                severity: :error,
                message: format(MSG_REMOVED, name: :cm_admin, replacement: :catalyst)
              ) do |corrector|
                corrector.replace(node.loc.selector, "catalyst")
              end
            else
              # A bare `cm_admin` call may be a user-defined helper — warn,
              # don't error, and don't autocorrect.
              add_offense(
                node.loc.selector,
                severity: :warning,
                message: format(MSG_REMOVED, name: :cm_admin, replacement: :catalyst)
              )
            end
            return
          end
          return unless dsl_call?(node)

          name = node.method_name
          replacement = ::Catalyst::DslConstants::REMOVED_DSL_NAMES[name]
          if replacement
            add_offense(
              node.loc.selector,
              severity: :error,
              message: format(MSG_REMOVED, name: name, replacement: replacement)
            ) do |corrector|
              corrector.replace(node.loc.selector, replacement.to_s)
            end
            return
          end

          replacement = ::Catalyst::DslConstants::DEPRECATED_DSL_NAMES[name]
          return unless replacement

          add_offense(
            node.loc.selector,
            severity: :warning,
            message: format(MSG_DEPRECATED, name: name, replacement: replacement)
          ) do |corrector|
            corrector.replace(node.loc.selector, replacement.to_s)
          end
        end
      end
    end
  end
end
