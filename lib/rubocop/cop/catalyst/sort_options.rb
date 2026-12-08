# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `sort` DSL calls: `column:` is a required keyword (ArgumentError
      # at boot when missing or when positional args are used), and
      # `default_direction`/`datatype` are silently normalized at runtime
      # (`direction.to_s.downcase` → "asc", `datatype.to_s.upcase` → "STRING")
      # — an invalid literal doesn't crash, it just does the wrong thing, so
      # those are warnings. A second `sort` for the same column silently
      # replaces the first (`@sort_columns.reject!`), also a warning.
      #
      # @example
      #   # bad
      #   sort display_name: "Created"          # ArgumentError at boot
      #   sort column: "x", datatype: "STRIN"   # silently becomes STRING
      #   sort column: "a"; sort column: "a"    # first is discarded
      #
      #   # good
      #   sort column: "created_at", display_name: "Created At", default_direction: "desc"
      class SortOptions < Base
        include Helpers

        MSG_MISSING_COLUMN = "`sort` requires a `column:` option."
        MSG_BLANK_COLUMN = "`sort column: %<value>s` normalizes to an empty name — the sort is silently ignored."
        MSG_POSITIONAL = "`sort` accepts keyword options only."
        MSG_DIRECTION = "Invalid `default_direction` `%<value>s` — silently normalized to `asc` (valid: asc, desc)."
        MSG_DATATYPE = "Invalid `datatype` `%<value>s` — silently normalized to `STRING` (valid: STRING, INTEGER, NUMERIC, DATE, TIMESTAMP)."
        MSG_DUPLICATE = "`sort` for column `%<name>s` is already declared — it silently replaces the earlier one."

        RESTRICT_ON_SEND = %i[sort].freeze

        def on_send(node)
          return unless node.method?(:sort)
          return unless dsl_call?(node)

          check_positional_args(node)
          check_column(node)
          check_normalized_option(node, :default_direction, ::Catalyst::DslConstants::SORT_DIRECTIONS, :downcase, MSG_DIRECTION)
          check_normalized_option(node, :datatype, ::Catalyst::DslConstants::SORT_DATATYPES, :upcase, MSG_DATATYPE)
          check_duplicate(node)
        end

        private

        def check_positional_args(node)
          node.arguments.each do |arg|
            next if arg.type?(:hash, :block_pass)

            add_offense(arg, severity: :error, message: MSG_POSITIONAL)
          end
        end

        def check_column(node)
          return if kwsplat_options?(node)

          pair = option_pair(node, :column)
          return add_offense(node, severity: :error, message: MSG_MISSING_COLUMN) unless pair
          return unless nil_or_false?(pair.value)

          # `column.to_s` normalizes nil/false to ""/"false" — no crash, but
          # the sort is meaningless.
          add_offense(
            pair.value,
            severity: :warning,
            message: format(MSG_BLANK_COLUMN, value: pair.value.source)
          )
        end

        # Runtime normalizes with to_s + case conversion before comparing, so
        # 'DESC'/:desc/String are all acceptable — only literals that still
        # miss after the same normalization are flagged.
        def check_normalized_option(node, option, allowed, transform, message)
          value = effective_option_pair(node, option)&.value
          return unless literal_node?(value)
          return if value.nil_type?

          normalized = value.type?(:sym, :str) ? value.value.to_s.public_send(transform) : nil
          return if normalized && allowed.include?(normalized)

          add_offense(value, severity: :warning, message: format(message, value: value.source))
        end

        # Model-level `sort` writes to one shared `@sort_columns` list — a
        # same-column repeat in any index/dashboard block replaces it. Inside
        # a `table` widget the sort lands on that table instead, so the dedup
        # scope is the nearest `table` block or the whole `catalyst` block.
        def check_duplicate(node)
          name = option_pair(node, :column)&.value
          return unless name&.type?(:sym, :str)

          context = node.each_ancestor(:any_block).find do |block|
            send = block.send_node
            send.receiver.nil? && %i[table catalyst cm_admin].include?(send.method_name)
          end
          return unless context

          replaced = context.each_descendant(:send).any? do |other|
            next false if !other.receiver.nil? || !other.method?(:sort)
            next false if inside_code_context?(other)
            next false unless other.source_range.begin_pos < node.source_range.begin_pos
            next false unless branch_compatible?(branch_path(other, context), branch_path(node, context))

            other_name = option_pair(other, :column)&.value
            other_name&.type?(:sym, :str) && other_name.value.to_s == name.value.to_s
          end
          return unless replaced

          add_offense(name, severity: :warning, message: format(MSG_DUPLICATE, name: name.value))
        end
      end
    end
  end
end
