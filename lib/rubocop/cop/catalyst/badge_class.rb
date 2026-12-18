# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `badge_class:` values on `column`, `field` and `filter` DSL calls. Only
      # `ct-badge-*` classes in `DslConstants::BADGE_CLASSES` are valid;
      # anything else fails boot-time validation.
      #
      # @example
      #   # bad
      #   column :status, field_type: :badge, badge_class: {published: "badge-green"}
      #
      #   # good
      #   column :status, field_type: :badge, badge_class: {published: "ct-badge-green"}
      class BadgeClass < Base
        include Helpers

        MSG = "Unknown badge class `%<klass>s`. Valid classes: %<classes>s."
        MSG_NOT_HASH = "`badge_class` must be a hash of status => `ct-badge-*` class."
        DSL_METHODS = %i[column field filter].freeze
        RESTRICT_ON_SEND = DSL_METHODS

        def on_send(node)
          return unless DSL_METHODS.include?(node.method_name)
          return unless dsl_call?(node)

          pair = option_pair(node, :badge_class)
          return unless pair

          hash = pair.value
          # `badge_class.blank?` guards the runtime check — nil/false/""/[]/{}
          # all stay valid; other non-hash literals crash on `.values` at boot.
          blank_literal = hash.nil_type? || hash.false_type? ||
            (hash.str_type? && hash.value.empty?) ||
            (hash.array_type? && hash.children.empty?) ||
            (hash.hash_type? && hash.pairs.empty?)
          provably_not_hash = literal_node?(hash) || %i[block dstr dsym xstr].include?(hash.type)
          return if blank_literal
          return add_offense(hash, message: MSG_NOT_HASH) if provably_not_hash && !hash.hash_type?
          return unless hash&.hash_type?

          hash.pairs.each do |hash_pair|
            value = hash_pair.value
            next unless literal_node?(value)
            next if value.type?(:sym, :str) && ::Catalyst::DslConstants::BADGE_CLASSES.include?(value.value.to_s)

            add_offense(value, message: format(MSG, klass: value.source, classes: ::Catalyst::DslConstants::BADGE_CLASSES.join(", ")))
          end
        end
      end
    end
  end
end
