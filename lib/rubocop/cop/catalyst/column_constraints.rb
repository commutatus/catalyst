# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks card-view column constraints that raise at boot:
      # same-column conflicts (`Column#validate_kanban_columns`) and the
      # `index`-only per-table limits (one lockable / card_image /
      # card_title, two card_footers) from `DslMethod#column`.
      #
      # @example
      #   # bad
      #   column :avatar, field_type: :badge, card_image: true
      #   column :id, lockable: true
      #   column :name, lockable: true
      #
      #   # good
      #   column :avatar, field_type: :image, card_image: true
      #   column :id, lockable: true
      class ColumnConstraints < Base
        include Helpers

        MSG_IMAGE_FOOTER = "`card_image` can't be combined with `card_footer` on the same column."
        MSG_IMAGE_TYPE = "`card_image` requires `field_type: :image`."
        MSG_TITLE = "`card_title` can't be combined with `card_image` or `card_footer`."
        MSG_UNIQUE = "Only one column can be `%<option>s` in a table."
        MSG_FOOTER_LIMIT = "Only two columns can be `card_footer` in a card view."
        LIMITED_OPTIONS = (
          ::Catalyst::DslConstants::COLUMN_UNIQUE_FLAGS + ::Catalyst::DslConstants::COLUMN_MAX_TWO_FLAGS
        ).freeze
        OPTION_LIMITS = ::Catalyst::DslConstants::COLUMN_MAX_TWO_FLAGS.to_h { |o| [o, 2] }.freeze
        RESTRICT_ON_SEND = %i[column].freeze

        # Same-column conflicts apply wherever `column` is called.
        def on_send(node)
          return unless node.method?(:column)
          return unless dsl_call?(node)

          card_image = truthy_literal_option?(node, :card_image)
          card_footer = truthy_literal_option?(node, :card_footer)
          card_title = truthy_literal_option?(node, :card_title)
          field_type = literal_option(node, :field_type)

          add_offense(node, message: MSG_IMAGE_FOOTER) if card_image && card_footer
          add_offense(option_pair(node, :field_type).value, message: MSG_IMAGE_TYPE) if card_image && field_type && field_type != :image
          add_offense(node, message: MSG_TITLE) if card_title && (card_image || card_footer)
        end

        # Per-table limits accumulate on the index action, so all `index`
        # blocks in the same `catalyst` block share one counter — the engine
        # appends columns to `@available_fields[:index]` across every block.
        def on_block(node)
          return unless %i[catalyst cm_admin].include?(node.method_name)
          return unless node.receiver.nil?

          # A call outside the `if` collides with flagged columns on either
          # arm of it — only different arms of one conditional are disjoint.
          index_columns(node).each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |send_node, prior|
            branch = branch_path(send_node, node)
            LIMITED_OPTIONS.each do |option|
              next unless truthy_literal_option?(send_node, option)

              prior[option] << branch
              colliding = prior[option].count { |prior_branch| branch_compatible?(branch, prior_branch) }
              limit = OPTION_LIMITS.fetch(option, 1)
              next if colliding <= limit

              message = format(MSG_UNIQUE, option: option)
              message = MSG_FOOTER_LIMIT if option == :card_footer
              add_offense(option_pair(send_node, option).value, message: message)
            end
          end
        end

        def on_numblock(node)
          on_block(node)
        end

        def on_itblock(node)
          on_block(node)
        end

        private

        # `column` sends whose enclosing DSL context is `index`, in source
        # order — columns inside nested `tab`/`table`/action blocks (or a
        # `table` widget, which stores them per-widget) belong to those
        # contexts, not to the index action.
        def index_columns(catalyst_block)
          catalyst_block.each_descendant(:send).select do |send_node|
            next false unless send_node.method?(:column) && dsl_call?(send_node)

            context_method(send_node) == :index
          end
        end
      end
    end
  end
end
