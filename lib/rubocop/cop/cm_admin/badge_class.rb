# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Checks `badge_class:` values on `column` and `field` DSL calls. Only
      # `cm-badge-*` classes in `DslConstants::BADGE_CLASSES` are valid;
      # anything else fails boot-time validation.
      #
      # @example
      #   # bad
      #   column :status, field_type: :badge, badge_class: {published: "badge-green"}
      #
      #   # good
      #   column :status, field_type: :badge, badge_class: {published: "cm-badge-green"}
      class BadgeClass < Base
        include Helpers

        MSG = "Unknown badge class `%<klass>s`. Valid classes: %<classes>s."
        MSG_NOT_HASH = "`badge_class` must be a hash of status => `cm-badge-*` class."
        DSL_METHODS = %i[column field].freeze
        RESTRICT_ON_SEND = DSL_METHODS

        def on_send(node)
          return unless DSL_METHODS.include?(node.method_name)
          return unless dsl_call?(node)

          pair = option_pair(node, :badge_class)
          return unless pair

          hash = pair.value
          # `badge_class.blank?` guards the runtime check — nil stays valid,
          # other non-hash values crash on `.values` at boot. Lambdas,
          # interpolated strings/symbols are provably non-hash.
          provably_not_hash = (literal_node?(hash) && !hash.nil_type?) || %i[block dstr dsym xstr].include?(hash.type)
          return add_offense(hash, message: MSG_NOT_HASH) if provably_not_hash && !hash.hash_type?
          return unless hash&.hash_type?

          hash.pairs.each do |hash_pair|
            value = hash_pair.value
            next unless literal_node?(value)
            next if value.str_type? && ::CmAdmin::DslConstants::BADGE_CLASSES.include?(value.value)

            add_offense(value, message: format(MSG, klass: value.source, classes: ::CmAdmin::DslConstants::BADGE_CLASSES.join(", ")))
          end
        end
      end
    end
  end
end
