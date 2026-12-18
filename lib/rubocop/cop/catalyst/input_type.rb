# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `input_type:` values on `form_field` DSL calls. Mirrors the
      # boot-time `VALID_INPUT_TYPES` check in `Catalyst::Models::FormField`.
      #
      # @example
      #   # bad
      #   form_field :status, input_type: :select
      #
      #   # good
      #   form_field :status, input_type: :single_select
      class InputType < Base
        include Helpers

        MSG = "Unknown input type `%<type>s`."
        MSG_ARITY = "`form_field` accepts a field name and an options hash only."
        MSG_OPTIONS = "Options must be a hash."

        RESTRICT_ON_SEND = %i[form_field].freeze

        def on_send(node)
          return unless node.method?(:form_field)
          return unless dsl_call?(node)

          check_call_shape(node)
          check_input_type(node)
        end

        private

        # `form_field(field_name, options = {}, _arg = nil)` — a third argument
        # is tolerated, a fourth is an ArgumentError.
        def check_call_shape(node)
          args = node.arguments.reject(&:block_pass_type?)
          return add_offense(node, message: MSG_ARITY) if args.size > 3

          options = args[1]
          add_offense(options, message: MSG_OPTIONS) if options && literal_node?(options) && !options.hash_type?
        end

        # `input_type.present?` gates inference — explicit nil/false are treated
        # as omitted and stay valid; every other literal must be whitelisted.
        def check_input_type(node)
          value = option_pair(node, :input_type)&.value
          return unless literal_node?(value)
          return if nil_or_false?(value)
          return if value.type?(:sym, :str) && ::Catalyst::DslConstants::INPUT_TYPES.include?(value.value.to_sym)

          add_offense(value, message: format(MSG, type: value.source))
        end
      end
    end
  end
end
