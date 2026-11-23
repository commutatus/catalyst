# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Checks option values on `custom_action` and `bulk_action` DSL calls:
      # `display_type`, `route_type`, `verb`, `alert_type`, `execution_mode`
      # must be from their whitelists, and `name:` is required.
      #
      # @example
      #   # bad
      #   custom_action name: "approve", display_type: :pop_up, route_type: "one"
      #   bulk_action display_name: "Approve", verb: :publish
      #
      #   # good
      #   custom_action name: "approve", display_type: :modal, route_type: "member", verb: :patch
      class ActionOptions < Base
        include Helpers

        MSG_INVALID = "Unknown `%<option>s` value `%<value>s`."
        MSG_MISSING_NAME = "`%<method>s` requires a `name:` option."
        MSG_POSITIONAL = "`%<method>s` accepts keyword options only."
        DSL_METHODS = %i[custom_action bulk_action].freeze
        RESTRICT_ON_SEND = DSL_METHODS

        OPTION_WHITELISTS = {
          display_type: ::CmAdmin::DslConstants::DISPLAY_TYPES,
          route_type: ::CmAdmin::DslConstants::ROUTE_TYPES,
          verb: ::CmAdmin::DslConstants::VERBS,
          alert_type: ::CmAdmin::DslConstants::ALERT_TYPES,
          execution_mode: ::CmAdmin::DslConstants::EXECUTION_MODES
        }.freeze

        # Options validated behind `value.present?` — nil/false skip validation.
        PRESENT_GATED = %i[route_type].freeze

        def on_send(node)
          return unless DSL_METHODS.include?(node.method_name)
          return unless dsl_call?(node)

          check_positional_args(node)
          check_name(node)
          OPTION_WHITELISTS.each_key { |option| check_option_value(node, option) }
        end

        private

        # `custom_action(name: nil, ...)` is keyword-only — positional args are
        # an ArgumentError at boot.
        def check_positional_args(node)
          node.arguments.each do |arg|
            next if arg.type?(:hash, :block_pass)

            add_offense(arg, severity: :error, message: format(MSG_POSITIONAL, method: node.method_name))
          end
        end

        # Options are applied via `send(...) unless value.nil?`, so a nil
        # literal just keeps the default; `present?`-gated options also accept
        # false. Any other literal must be whitelisted.
        # Pairs before a `**opts` splat may be overridden — only check pairs
        # that provably win the merge (no splat, or pair after the splat).
        def check_option_value(node, option)
          value = effective_option_pair(node, option)&.value
          return unless literal_node?(value)
          return if value.nil_type?
          return if value.false_type? && PRESENT_GATED.include?(option)

          allowed = OPTION_WHITELISTS[option]
          return if value.type?(:sym, :str) && allowed.include?(value.value.to_sym)

          add_offense(value, severity: :error, message: format(MSG_INVALID, option: option, value: value.source))
        end

        # `name: nil`/`false` skips the `send(...) unless nil` setter, leaving
        # the action nameless — silent breakage, same as omitting the option.
        def check_name(node)
          return if kwsplat_options?(node)

          pair = option_pair(node, :name)
          return if pair && !nil_or_false?(pair.value)

          # No boot-time raise — the action registers nameless and `find_by`
          # never matches it, so routes silently miss. Warning, not error.
          add_offense(node, severity: :warning, message: format(MSG_MISSING_NAME, method: node.method_name))
        end
      end
    end
  end
end
