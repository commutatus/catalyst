# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Flags DSL calls missing a required positional argument — the runtime
      # signatures declare them without defaults, so calling with too few
      # arguments raises ArgumentError at boot.
      #
      # @example
      #   # bad
      #   column
      #   tab :users
      #
      #   # good
      #   column :email
      #   tab :users, :index
      class MissingArgument < Base
        include Helpers

        MSG = "`%<method>s` accepts %<range>s positional argument(s); this call raises ArgumentError at boot."
        MSG_KWARG = "`%<method>s` requires %<keys>s — omitting raises ArgumentError at boot."

        RESTRICT_ON_SEND = (
          ::CmAdmin::DslConstants::POSITIONAL_ARITY.keys +
          ::CmAdmin::DslConstants::REQUIRED_KWARGS.keys
        ).uniq.freeze

        def on_send(node)
          return unless dsl_call?(node)
          return if node.arguments.any?(&:splat_type?)

          check_positional(node)
          check_required_kwargs(node)
        end

        private

        def check_positional(node)
          arity = ::CmAdmin::DslConstants::POSITIONAL_ARITY[node.method_name]
          return unless arity

          provided = positional_count(node)
          return if arity.cover?(provided)

          add_offense(node, message: format(MSG, method: node.method_name, range: arity_label(arity)))
        end

        # A `**splat` may supply required keys — skip when one is present.
        def check_required_kwargs(node)
          required = ::CmAdmin::DslConstants::REQUIRED_KWARGS[node.method_name]
          return unless required

          options = node.arguments.last
          return if options&.hash_type? && options.children.any?(&:kwsplat_type?)

          present = options&.hash_type? ? options.keys.filter_map { |k| k.value.to_sym if k.type?(:sym, :str) } : []
          missing = required - present
          return if missing.empty?

          keys = missing.map { |k| "`#{k}:`" }.join(", ")
          add_offense(node, message: format(MSG_KWARG, method: node.method_name, keys: keys))
        end

        # A trailing keyword-style hash (no braces) is consumed as
        # keywords/options, not a positional argument. A braced hash is
        # positional. Earlier hashes are always positional.
        def positional_count(node)
          args = node.arguments.dup
          args.pop while args.last&.block_pass_type?
          last = args.last
          args.pop if last&.hash_type? && !last.braces?
          args.size
        end

        def arity_label(arity)
          return "no" if arity == (0..0)
          return arity.begin.to_s if arity.begin == arity.end

          "#{arity.begin}–#{arity.end}"
        end
      end
    end
  end
end
