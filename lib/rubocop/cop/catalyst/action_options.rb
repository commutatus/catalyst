# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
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
        MSG_DEPRECATED_VALUE = "`display_type: :icon_only` is deprecated."
        MSG_POSITIONAL = "`%<method>s` accepts keyword options only."
        DSL_METHODS = %i[custom_action bulk_action].freeze
        RESTRICT_ON_SEND = DSL_METHODS

        OPTION_WHITELISTS = ::Catalyst::DslConstants::ACTION_VALUE_ENUMS.freeze

        # Options validated behind `value.present?` — nil/false skip validation.
        PRESENT_GATED = %i[route_type].freeze

        def on_send(node)
          return unless DSL_METHODS.include?(node.method_name)
          return unless dsl_call?(node)

          check_positional_args(node)
          check_required_values(node)
          check_deprecated_display_type(node)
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

          allowed = OPTION_WHITELISTS[option][:values]
          return if value.type?(:sym, :str) && allowed.include?(value.value.to_sym)

          add_offense(
            value,
            severity: OPTION_WHITELISTS[option][:severity],
            message: format(MSG_INVALID, option: option, value: value.source)
          )
        end

        # A literal nil/false overwrites the option's default and crashes the
        # consumer — `nil.to_sym` in validation at boot, or an unconditional
        # `value.call` at request time. `effective_option_pair` skips pairs a
        # `**opts` splat can still override.
        def check_required_values(node)
          ::Catalyst::DslConstants::NONNIL_OPTIONS[node.method_name].each do |key|
            pair = effective_option_pair(node, key)
            next unless pair && nil_or_false?(pair.value)

            add_offense(pair.value, severity: :error, message: "`#{key}:` for `#{node.method_name}` can't be nil/false — the engine calls or validates it unconditionally.")
          end
        end

        # `display_type: :icon_only` is still whitelisted but documented
        # deprecated — warn so callers migrate to `button`/`link`.
        def check_deprecated_display_type(node)
          pair = effective_option_pair(node, :display_type)
          value = pair&.value
          return unless value&.sym_type? && ::Catalyst::DslConstants::DEPRECATED_DISPLAY_TYPES.include?(value.value)

          add_offense(value, severity: :warning, message: MSG_DEPRECATED_VALUE)
        end
      end
    end
  end
end
