# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Checks card-view column constraints that raise at boot:
      # same-column conflicts (`Column#validate_kanban_columns`) and the
      # `cm_index`-only per-table limits (one lockable / card_image /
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
        LIMITED_OPTIONS = %i[lockable card_image card_title card_footer].freeze
        OPTION_LIMITS = {
          card_footer: 2
        }.freeze
        RESTRICT_ON_SEND = %i[column].freeze

        # Blocks that rebind @current_action — `column` calls nested inside one
        # belong to that action, not to the index.
        ACTION_CONTEXTS = %i[
          cm_index cm_show cm_new cm_edit cm_dashboard custom_action bulk_action tab
        ].freeze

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

        # Per-table limits accumulate on the index action, so all `cm_index`
        # blocks in the same `cm_admin` block share one counter — the engine
        # appends columns to `@available_fields[:index]` across every block.
        def on_block(node)
          return unless node.method?(:cm_admin)
          return unless node.receiver.nil?

          index_columns(node).each_with_object(Hash.new(0)) do |send_node, counts|
            LIMITED_OPTIONS.each do |option|
              next unless truthy_literal_option?(send_node, option)

              counts[option] += 1
              limit = OPTION_LIMITS.fetch(option, 1)
              next if counts[option] <= limit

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

        # `column` sends whose nearest enclosing action context is `cm_index`,
        # in source order — columns inside nested `tab`/`table`/action blocks
        # belong to those contexts, not to the index action.
        def index_columns(cm_admin_block)
          cm_admin_block.each_descendant(:send).select do |send_node|
            next false unless send_node.method?(:column) && dsl_call?(send_node)

            context = send_node.each_ancestor(:any_block).find do |block|
              ACTION_CONTEXTS.include?(block.method_name)
            end
            context&.method?(:cm_index)
          end
        end
      end
    end
  end
end
