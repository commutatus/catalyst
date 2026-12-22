# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `filter` DSL calls: the filter type must be a valid symbol and
      # an array of column names is only allowed for `:search` filters.
      # Mirrors `Catalyst::Models::Filter` boot-time validation.
      #
      # @example
      #   # bad
      #   filter %i[a b], :multi_select
      #   filter :status, :select
      #
      #   # good
      #   filter %i[a b], :search
      #   filter :status, :multi_select
      class FilterArgs < Base
        include Helpers

        MSG_TYPE = "Unknown filter type `%<type>s`."
        FILTER_TYPE_LIST = ::Catalyst::DslConstants::FILTER_TYPES.map { |t| ":#{t}" }.join(", ").freeze
        MSG_MISSING_TYPE = "Provide a filter type before the options hash (#{FILTER_TYPE_LIST}).".freeze
        MSG_ARRAY = "An array of column names is only allowed for `:search` filters."
        MSG_ARITY = "`filter` accepts at most a column, a filter type and an options hash."
        MSG_OPTIONS = "Filter options must be a hash."

        RESTRICT_ON_SEND = %i[filter].freeze

        def on_send(node)
          return unless node.method?(:filter)
          return unless dsl_call?(node)

          args = node.arguments.reject(&:block_pass_type?)
          return add_offense(node, message: MSG_ARITY) if args.size > 3

          column_arg = args[0]
          type_arg = args[1]
          options_arg = args[2]
          check_type_arg(type_arg)
          check_options_arg(options_arg)
          check_array(column_arg, type_arg)
        end

        private

        def check_type_arg(type_arg)
          return if type_arg.nil?
          return add_offense(type_arg, message: MSG_MISSING_TYPE) if type_arg.hash_type?
          return unless literal_node?(type_arg)
          # nil/false go through enum auto-detection — valid on enum columns,
          # unknowable statically.
          return if nil_or_false?(type_arg)

          value = type_arg.value if type_arg.type?(:sym, :str)
          return if value && ::Catalyst::DslConstants::FILTER_TYPES.include?(value.to_sym)

          add_offense(type_arg, message: format(MSG_TYPE, type: type_arg.source))
        end

        def check_options_arg(options_arg)
          return unless options_arg && literal_node?(options_arg) && !options_arg.hash_type?

          add_offense(options_arg, message: MSG_OPTIONS)
        end

        # Runtime guard: `is_a?(Array) && size > 1 && filter_type.to_sym != :search`
        # — a single-element array unwraps, and `to_sym` accepts "search".
        def check_array(column_arg, type_arg)
          return unless column_arg&.array_type? && column_arg.children.size > 1
          return if type_arg&.type?(:sym, :str) && type_arg.value.to_sym == :search

          add_offense(column_arg, message: MSG_ARRAY)
        end
      end
    end
  end
end
