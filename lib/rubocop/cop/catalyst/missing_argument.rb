# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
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
        MSG_SHAPE = "`%<method>s` expects a %<shape>s here — `%<value>s` raises NoMethodError at boot."
        MSG_SHAPE_SILENT = "`%<method>s` expects a %<shape>s here — `%<value>s` is silently ignored."

        RESTRICT_ON_SEND = (
          ::Catalyst::DslConstants::POSITIONAL_ARITY.keys +
          ::Catalyst::DslConstants::REQUIRED_KWARGS.keys
        ).uniq.freeze

        def on_send(node)
          return unless dsl_call?(node)
          return if node.arguments.any?(&:splat_type?)

          check_positional(node)
          check_required_kwargs(node)
          check_arg_shape(node)
        end

        private

        def check_positional(node)
          arity = ::Catalyst::DslConstants::POSITIONAL_ARITY[node.method_name]
          return unless arity

          # `alert_box` is kwargs-only at model level (dsl_method.rb) — only
          # the Section receiver accepts a positional options hash.
          if node.method?(:alert_box) &&
              !::Catalyst::DslConstants::ENTITY_CONTEXTS.include?(context_method(node))
            arity = (0..0)
          end

          provided = positional_count(node)
          return if arity.cover?(provided)

          add_offense(node, message: format(MSG, method: node.method_name, range: arity_label(arity)))
        end

        # A `**splat` may supply required keys — skip when one is present.
        def check_required_kwargs(node)
          required = ::Catalyst::DslConstants::REQUIRED_KWARGS[node.method_name]
          return unless required

          options = node.arguments.last
          return if options&.hash_type? && options.children.any?(&:kwsplat_type?)

          # String hash keys can't satisfy Ruby kwargs — `"name" => "x"`
          # raises ArgumentError just like an omission.
          present = options&.hash_type? ? options.keys.filter_map { |k| k.value if k.sym_type? } : []
          missing = required - present
          return if missing.empty?

          keys = missing.map { |k| "`#{k}:`" }.join(", ")
          add_offense(node, message: format(MSG_KWARG, method: node.method_name, keys: keys))
        end

        # A trailing bare hash maps to keywords for kwarg-signature methods,
        # but to the positional `options = {}` param for option-hash methods
        # (`column :x, field_type: :b` is 2 positionals at runtime). A braced
        # hash is always positional.
        def positional_count(node)
          args = node.arguments.dup
          args.pop while args.last&.block_pass_type?
          last = args.last
          kwarg_method = ::Catalyst::DslConstants::KWARG_KEYS.key?(node.method_name)
          args.pop if last&.hash_type? && !last.braces? && kwarg_method
          args.size
        end

        # `chart :x, "y"` — the runtime iterates the options value and a
        # literal non-hash/array crashes. Variables are skipped (can't prove).
        # `all_db_columns` calls `options.include?(:exclude)` — only an Array
        # answers `false` and is silently ignored (String raises TypeError);
        # `alert_box` iterates `options.each`, which raises on both.
        def check_arg_shape(node)
          shape = ::Catalyst::DslConstants::ARG_SHAPES[node.method_name]
          return unless shape

          index, expected = shape
          arg = node.arguments[index]
          return unless literal_node?(arg)
          return if (expected == :hash) ? arg.hash_type? : arg.array_type?

          silent = node.method?(:all_db_columns) && arg.array_type?
          add_offense(
            arg,
            severity: silent ? :warning : :error,
            message: format(silent ? MSG_SHAPE_SILENT : MSG_SHAPE, method: node.method_name, shape: expected, value: arg.source)
          )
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
