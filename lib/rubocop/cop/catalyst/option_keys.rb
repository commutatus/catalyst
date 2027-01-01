# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Flags unknown option keys on DSL calls:
      #
      # - Keyword-signature methods (`index`, `custom_action`, `tab`, …)
      #   raise ArgumentError on an unknown key (KWARG_KEYS).
      # - Options-hash methods forward every key via `send("#{key}=", v)` —
      #   `input_tpye:` is a NoMethodError at boot (OPTION_KEYS).
      #   `field`/`column`/`form_field` skip nil values, so `key: nil` is
      #   dead config (warning) and a non-literal value is a possible crash.
      # - `table` silently drops unknown keys (warning).
      #
      # @example
      #   # bad
      #   form_field :email, input_tpye: :email   # NoMethodError at boot
      #   index dispaly_name: "x"                 # ArgumentError at boot
      #   field :name, copyible: nil              # silently ignored
      #
      #   # good
      #   form_field :email, input_type: :email
      class OptionKeys < Base
        include Helpers

        MSG_UNKNOWN = "Unknown option `%<key>s` for `%<method>s` — raises at boot."
        MSG_KEYWORD = "Unknown option `%<key>s` for `%<method>s` — raises ArgumentError at boot."
        MSG_DEAD = "Unknown option `%<key>s` for `%<method>s` — silently ignored."
        MSG_MAYBE = "Unknown option `%<key>s` for `%<method>s` — NoMethodError at boot if the value is non-nil."
        MSG_REMOVED = "`%<key>s:` is no longer supported on `%<method>s` — use `%<replacement>s:` instead."
        UNPROVABLE = :__unprovable__
        private_constant :UNPROVABLE
        DSL_METHODS = (
          ::Catalyst::DslConstants::OPTION_KEYS.keys +
          ::Catalyst::DslConstants::KWARG_KEYS.keys
        ).freeze
        RESTRICT_ON_SEND = DSL_METHODS

        def on_send(node)
          return unless DSL_METHODS.include?(node.method_name)
          return unless dsl_call?(node)

          options = options_hash(node)
          return unless options

          checkable_pairs(options).each do |pair|
            next unless pair.key.type?(:sym, :str)

            key = pair.key.value.to_sym
            removed = removed_option(node.method_name, key)
            if removed
              add_offense(pair.key, severity: :error, message: format(MSG_REMOVED, key: key, method: node.method_name, replacement: removed))
              next
            end

            if known_key?(node.method_name, key)
              next if check_nil_literal(node, pair, key)

              check_value_enum(node, pair, key)
              check_callable(node, pair, key)
              check_callable_or_literal(node, pair, key)
              next
            end

            case option_outcome(node, pair)
            when :keyword
              add_offense(pair.key, severity: :error, message: format(MSG_KEYWORD, key: key, method: node.method_name))
            when :dead
              add_offense(
                pair.key, severity: :warning, message: format(MSG_DEAD, key: key, method: node.method_name)
              )
            when :maybe
              add_offense(
                pair.key, severity: :warning, message: format(MSG_MAYBE, key: key, method: node.method_name)
              )
            else
              add_offense(pair.key, severity: :error, message: format(MSG_UNKNOWN, key: key, method: node.method_name))
            end
          end
        end

        private

        def known_key?(method, key)
          kwarg = ::Catalyst::DslConstants::KWARG_KEYS[method]
          return kwarg.include?(key) if kwarg

          ::Catalyst::DslConstants::OPTION_KEYS[method].include?(key)
        end

        # A literal `nil` overwrites the option's default (the send-loops have
        # no nil guard) and the engine crashes calling or validating it.
        # `custom_action`/`bulk_action` are exempt — ActionOptions' required-
        # value check owns those methods.
        def check_nil_literal(node, pair, key)
          method = node.method_name
          return false if %i[custom_action bulk_action].include?(method)
          return false unless ::Catalyst::DslConstants::NONNIL_OPTIONS.fetch(method, []).include?(key)
          return false unless pair.value.nil_type?

          add_offense(
            pair.value,
            severity: :error,
            message: "`#{key}:` for `#{method}` can't be `nil` — the engine calls or validates it unconditionally."
          )
          true
        end

        # Keys the runtime removed entirely — they raise a dedicated error
        # pointing at the replacement.
        def removed_option(method, key)
          case method
          when :filter then ::Catalyst::DslConstants::DEPRECATED_FILTER_OPTIONS[key]
          when :form_field then ::Catalyst::DslConstants::DEPRECATED_FORM_FIELD_OPTIONS[key]
          end
        end

        # Literal values the runtime whitelists — severity follows what the
        # engine does with a bad value (:error raises, :warning misrenders).
        # Whether nil is legal is per-key: runtime either treats it as unset
        # or crashes (importer_type calls nil.to_sym). `strict_syms` lists
        # values compared with `==` against a Symbol somewhere — a matching
        # String silently takes the other branch.
        def check_value_enum(node, pair, key)
          enum = ::Catalyst::DslConstants::VALUE_ENUMS.dig(node.method_name, key)
          return unless enum

          literal = enum_literal(pair.value)
          return if literal.equal?(UNPROVABLE)
          return if literal.nil? && enum[:allow_nil]
          if enum[:values].map(&:to_s).include?(literal)
            if pair.value.str_type? && enum[:strict_syms]&.include?(pair.value.value.to_sym)
              add_offense(
                pair.value,
                severity: :warning,
                message: "`#{key}:` for `#{node.method_name}` is compared `== :#{literal}` — the String never matches and silently takes the other branch."
              )
            end
            return
          end

          allowed = enum[:values].map(&:inspect).join(", ")
          consequence = (enum[:severity] == :error) ? "raises at boot" : "silently falls back to a default"
          add_offense(
            pair.value,
            severity: enum[:severity],
            message: "`#{key}:` for `#{node.method_name}` must be one of #{allowed} — #{consequence}."
          )
        end

        def enum_literal(value)
          return value.value.to_s if value.type?(:sym, :str)
          return "true" if value.true_type?
          return "false" if value.false_type?
          return nil if value.nil_type?

          UNPROVABLE
        end

        # Options the engine `.call`s at request time. A literal non-callable
        # provably raises NoMethodError; a lambda whose required parameters
        # exceed the call arity raises ArgumentError. `proc`/`Proc.new`
        # tolerate any arity, and non-literals can't be proven.
        def check_callable(node, pair, key)
          expected = ::Catalyst::DslConstants::CALLABLE_OPTIONS.dig(node.method_name, key)
          return unless expected

          value = pair.value
          return if value.nil_type?
          return if value.false_type? && node.method?(:tab) && key == :allow_create_action

          if value.block_type?
            check_lambda_arity(node, pair, key, expected, value)
            return
          end

          return unless literal_node?(value)

          add_offense(
            value,
            severity: :error,
            message: "`#{key}:` for `#{node.method_name}` must be a callable — #{value.source} raises NoMethodError at request time."
          )
        end

        # Options that accept literals OR callables — `resolve_field_attribute`
        # returns non-callables as-is, so only a literal lambda's arity is
        # checkable.
        def check_callable_or_literal(node, pair, key)
          expected = ::Catalyst::DslConstants::CALLABLE_OR_LITERAL.dig(node.method_name, key)
          return unless expected

          value = pair.value
          return unless value.block_type?

          check_lambda_arity(node, pair, key, expected, value)
        end

        # A lambda `->(a, *b)` or `->(a, b = nil)` accepts a call with fewer
        # args than its parameter list — only the required count must fit
        # inside the engine's call arity.
        def check_lambda_arity(node, pair, key, expected, block)
          send = block.send_node
          return unless send.method?(:lambda) || send.lambda_literal?

          args = block.arguments
          return if args.any?(&:restarg_type?)

          positional = args.select { |arg| %i[arg optarg mlhs].include?(arg.type) }
          required = positional.count(&:arg_type?) + positional.count(&:mlhs_type?)
          max = positional.size
          accepted = expected.is_a?(Range) ? expected : (expected..expected)
          return if accepted.any? { |n| n.between?(required, max) }

          arity_label = expected.is_a?(Range) ? "#{expected.begin}-#{expected.end}" : expected
          add_offense(
            block,
            severity: :error,
            message: "`#{key}:` for `#{node.method_name}` is called with #{arity_label} argument(s) — this lambda takes #{required} and raises ArgumentError."
          )
        end

        # Only pairs after the last `**splat` are checkable — a splat can
        # override an earlier key with a valid (or nil) value.
        def checkable_pairs(options)
          last_splat = options.children.rindex(&:kwsplat_type?)
          pairs = options.pairs
          return pairs unless last_splat

          pairs.select { |pair| options.children.index { |c| c.equal?(pair) } > last_splat }
        end

        # Unknown keywords always raise; `table`/`all_db_columns` silently
        # drop unknown keys (respond_to?-guarded send); a nil value on a
        # nil-guarded model is dead config; non-literal values on nil-guarded
        # models are possible-but-unproven crashes.
        def option_outcome(node, pair)
          method = node.method_name
          return :keyword if ::Catalyst::DslConstants::KWARG_KEYS.key?(method)
          return :dead if ::Catalyst::DslConstants::SILENT_IGNORE_OPTION_METHODS.include?(method)
          return :crash unless ::Catalyst::DslConstants::NIL_GUARDED_OPTION_METHODS.include?(method)
          return :dead if pair.value.nil_type?

          literal_node?(pair.value) ? :crash : :maybe
        end
      end
    end
  end
end
