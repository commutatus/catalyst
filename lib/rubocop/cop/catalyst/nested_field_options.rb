# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `nested_form_field` options: `grid_column_count` must be an
      # integer in 1..12 and `default_view_type` must be `:table` or `:grid`.
      # Mirrors `Catalyst::Models::NestedField#validate_arguments`.
      #
      # @example
      #   # bad
      #   nested_form_field :items, grid_column_count: 13, default_view_type: :cards
      #
      #   # good
      #   nested_form_field :items, grid_column_count: 4, default_view_type: :grid
      class NestedFieldOptions < Base
        include Helpers

        MSG_GRID = "`grid_column_count` must be between 1 and 12."
        MSG_VIEW = "Unknown `default_view_type` `%<value>s`. Valid: :table, :grid."
        MSG_ARITY = "`nested_form_field` accepts a field name and an options hash only."
        MSG_OPTIONS = "Options must be a hash."
        VIEW_TYPES = ::Catalyst::DslConstants::NESTED_VIEW_TYPES.freeze

        RESTRICT_ON_SEND = %i[nested_form_field].freeze

        def on_send(node)
          return unless node.method?(:nested_form_field)
          return unless dsl_call?(node)

          check_call_shape(node)
          check_grid_column_count(node)
          check_default_view_type(node)
        end

        private

        def check_call_shape(node)
          args = node.arguments.reject(&:block_pass_type?)
          return add_offense(node, message: MSG_ARITY) if args.size > 2

          options = args[1]
          add_offense(options, message: MSG_OPTIONS) if options && literal_node?(options) && !options.hash_type?
        end

        # `send(...) unless nil` keeps the default for nil; Range#cover? also
        # accepts floats, matching `(1..12).exclude?` at runtime.
        def check_grid_column_count(node)
          value = option_pair(node, :grid_column_count)&.value
          return unless literal_node?(value) && !value.nil_type?
          return if value.type?(:int, :float) && (1..12).cover?(value.value)

          add_offense(value, message: MSG_GRID)
        end

        # `%i[table grid].exclude?` compares raw values — a `"table"` string
        # raises at boot, so only symbols pass.
        def check_default_view_type(node)
          value = option_pair(node, :default_view_type)&.value
          return unless literal_node?(value) && !value.nil_type?
          return if value.sym_type? && VIEW_TYPES.include?(value.value)

          add_offense(value, message: format(MSG_VIEW, value: value.source))
        end
      end
    end
  end
end
