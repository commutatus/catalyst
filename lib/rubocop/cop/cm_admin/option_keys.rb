# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Flags unknown option keys on DSL calls:
      #
      # - Keyword-signature methods (`cm_index`, `custom_action`, `tab`, …)
      #   raise ArgumentError on an unknown key (KWARG_KEYS).
      # - Options-hash methods forward every key via `send("#{key}=", v)` —
      #   `input_tpye:` is a NoMethodError at boot (OPTION_KEYS).
      #   `field`/`column`/`form_field` skip nil values, so `key: nil` is
      #   dead config (warning) and a non-literal value is a possible crash.
      # - `table`/`all_db_columns` silently drop unknown keys (warning).
      #
      # @example
      #   # bad
      #   form_field :email, input_tpye: :email   # NoMethodError at boot
      #   cm_index dispaly_name: "x"              # ArgumentError at boot
      #   field :name, copyible: nil              # silently ignored
      #
      #   # good
      #   form_field :email, input_type: :email
      class OptionKeys < Base
        include Helpers

        MSG_UNKNOWN = "Unknown option `%<key>s` for `%<method>s` — raises NoMethodError at boot."
        MSG_KEYWORD = "Unknown option `%<key>s` for `%<method>s` — raises ArgumentError at boot."
        MSG_DEAD = "Unknown option `%<key>s` for `%<method>s` — silently ignored."
        MSG_MAYBE = "Unknown option `%<key>s` for `%<method>s` — NoMethodError at boot if the value is non-nil."
        UNPROVABLE = :__unprovable__
        private_constant :UNPROVABLE
        DSL_METHODS = (
          ::CmAdmin::DslConstants::OPTION_KEYS.keys +
          ::CmAdmin::DslConstants::KWARG_KEYS.keys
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
            if known_key?(node.method_name, key)
              check_value_enum(node, pair, key)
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
          kwarg = ::CmAdmin::DslConstants::KWARG_KEYS[method]
          return kwarg.include?(key) if kwarg

          ::CmAdmin::DslConstants::OPTION_KEYS[method].include?(key)
        end

        # Literal values the runtime whitelists — anything else raises at
        # boot. Whether nil is legal is per-key: runtime either treats it
        # as unset or crashes (importer_type calls nil.to_sym).
        def check_value_enum(node, pair, key)
          enum = ::CmAdmin::DslConstants::VALUE_ENUMS.dig(node.method_name, key)
          return unless enum

          literal = enum_literal(pair.value)
          return if literal.equal?(UNPROVABLE)
          return if literal.nil? && enum[:allow_nil]
          return if enum[:values].map(&:to_s).include?(literal)

          allowed = enum[:values].map(&:inspect).join(", ")
          add_offense(pair.value, severity: :error, message: "`#{key}:` for `#{node.method_name}` must be one of #{allowed} — raises at boot.")
        end

        def enum_literal(value)
          return value.value.to_s if value.type?(:sym, :str)
          return "true" if value.true_type?
          return "false" if value.false_type?
          return nil if value.nil_type?

          UNPROVABLE
        end

        # Only pairs after the last `**splat` are checkable — a splat can
        # override an earlier key with a valid (or nil) value.
        def checkable_pairs(options)
          last_splat = options.children.rindex(&:kwsplat_type?)
          pairs = options.pairs
          return pairs unless last_splat

          pairs.select { |pair| options.children.index(pair) > last_splat }
        end

        # Unknown keywords always raise; `table`/`all_db_columns` silently
        # drop unknown keys (respond_to?-guarded send); a nil value on a
        # nil-guarded model is dead config; non-literal values on nil-guarded
        # models are possible-but-unproven crashes.
        def option_outcome(node, pair)
          method = node.method_name
          return :keyword if ::CmAdmin::DslConstants::KWARG_KEYS.key?(method)
          return :dead if ::CmAdmin::DslConstants::SILENT_IGNORE_OPTION_METHODS.include?(method)
          return :crash unless ::CmAdmin::DslConstants::NIL_GUARDED_OPTION_METHODS.include?(method)
          return :dead if pair.value.nil_type?

          literal_node?(pair.value) ? :crash : :maybe
        end
      end
    end
  end
end
