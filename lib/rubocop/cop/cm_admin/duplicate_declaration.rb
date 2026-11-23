# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Flags DSL calls re-declaring the same name inside one block. The
      # engine either silently drops the repeat (`column` is deduped by
      # `field_name` — the second call is a no-op) or appends it twice
      # (`field`/`form_field`/`filter`/`tab`/`step` render or register twice).
      #
      # @example
      #   # bad
      #   cm_index do
      #     column :status
      #     column :status, field_type: :badge   # silently ignored
      #   end
      #
      #   # good — one declaration per name per block
      #   cm_index do
      #     column :status, field_type: :badge
      #   end
      class DuplicateDeclaration < Base
        include Helpers

        MSG = "`%<method>s` `%<name>s` is already declared in this block."
        TRACKED_METHODS = %i[column field form_field nested_form_field filter tab step].freeze

        def on_block(node)
          return unless dsl_call?(node.send_node)

          seen = {}
          node.each_descendant(:send) do |send_node|
            next unless TRACKED_METHODS.include?(send_node.method_name)
            next unless dsl_call?(send_node)
            next unless parent_block(send_node).equal?(node)

            name_node = send_node.first_argument
            next unless name_node&.type?(:sym, :str)

            identifier = declaration_identifier(send_node)
            next if identifier == :skip

            key = [send_node.method_name, name_node.value.to_s, identifier, branch_path(send_node, node)]
            add_offense(name_node, message: format(MSG, method: send_node.method_name, name: name_node.value)) if seen[key]
            seen[key] = true
          end
        end

        def on_numblock(node)
          on_block(node)
        end

        def on_itblock(node)
          on_block(node)
        end

        private

        # Association fields resolve to `"#{association_name}_#{field_name}"`,
        # so `field :x, association_name: :coach` and `:student` are distinct
        # declarations — the runtime dedup (`dsl_method.rb`) only terminates a
        # repeat when the names AND association_names match. Dynamic
        # field_type/association_name can hide an `:association`, so skip them.
        def declaration_identifier(send_node)
          return nil unless %i[field column].include?(send_node.method_name)

          field_type = option_pair(send_node, :field_type)&.value
          return :skip if field_type && !literal_node?(field_type)
          return :skip if field_type.nil? && option_pair(send_node, :association_name)
          return nil unless field_type&.type?(:sym, :str) && field_type.value.to_s == "association"

          association = option_pair(send_node, :association_name)&.value
          return :skip if association && !literal_node?(association)

          association&.value.to_s
        end
      end
    end
  end
end
