# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Checks that context-sensitive DSL blocks appear only where the engine
      # allows them, and that form-type actions declare a `form` block.
      # Mirrors boot-time raises in `Model#step` and `DslMethod#form`.
      #
      # @example
      #   # bad — step outside cm_new/cm_edit raises at boot
      #   cm_index do
      #     step "Details" do
      #     end
      #   end
      #
      #   # bad — form without custom_action/bulk_action raises at boot
      #   cm_new do
      #     form do
      #     end
      #   end
      #
      #   # bad — form action without a form block is ignored at runtime
      #   custom_action name: "assign", display_type: :form_modal do
      #     on_submit do
      #       record
      #     end
      #   end
      #
      #   # good
      #   custom_action name: "assign", display_type: :form_modal do
      #     form do
      #       cm_section "" do
      #         form_field :user_id, input_type: :single_select
      #       end
      #     end
      #     on_submit do
      #       record
      #     end
      #   end
      class BlockContext < Base
        include Helpers

        MSG_STEP = "`step` blocks can only be used inside `cm_new` or `cm_edit`."
        MSG_FORM = "`form` blocks can only be used inside `custom_action` or `bulk_action`."
        MSG_ON_SUBMIT = "`on_submit` is only defined inside a form-type `custom_action`/`bulk_action` block."
        MSG_DEAD_BLOCK = "`%<method>s` does not accept a block — it is silently dropped at boot."
        MSG_MISSING_FORM = "A `display_type: %<type>s` action requires a `form` block."
        # `bulk_action` yields only for :form_modal; `custom_action` also yields
        # for :form_page — matching the engine's per-method branches.
        FORM_DISPLAY_TYPES = {
          custom_action: %i[form_modal form_page],
          bulk_action: %i[form_modal]
        }.freeze
        FORM_BLOCK_METHODS = %i[step form on_submit custom_action bulk_action].freeze
        RESTRICT_ON_SEND = %i[custom_action bulk_action].freeze

        # The engine `yield`s unconditionally for form display types — a
        # blockless form action crashes with LocalJumpError at boot.
        def on_send(node)
          return unless %i[custom_action bulk_action].include?(node.method_name)
          return unless dsl_call?(node)
          return unless FORM_DISPLAY_TYPES[node.method_name]&.include?(literal_option(node, :display_type)&.to_sym)
          return if node.block_node || node.arguments.any?(&:block_pass_type?)

          display_type = literal_option(node, :display_type)
          add_offense(node.loc.selector, severity: :error, message: format(MSG_MISSING_FORM, type: display_type.inspect))
        end

        # Placement is checked against the *direct* parent block, not just any
        # ancestor — `step` inside `cm_section` inside `cm_new` still evaluates
        # on the Section entity and raises NoMethodError at boot.
        def on_block(node)
          send_node = node.send_node
          return unless dsl_call?(send_node)

          if ::CmAdmin::DslConstants::DEAD_BLOCK_METHODS.include?(send_node.method_name)
            add_offense(
              send_node.loc.selector,
              severity: :warning,
              message: format(MSG_DEAD_BLOCK, method: send_node.method_name)
            )
            return
          end
          return unless FORM_BLOCK_METHODS.include?(send_node.method_name)

          parent_method = parent_block(send_node)&.send_node&.method_name
          case send_node.method_name
          when :step
            add_offense(send_node.loc.selector, severity: :error, message: MSG_STEP) unless %i[cm_new cm_edit].include?(parent_method)
            check_step_name(send_node)
          when :form, :on_submit
            unless %i[custom_action bulk_action].include?(parent_method)
              add_offense(send_node.loc.selector, severity: :error, message: send_node.method?(:form) ? MSG_FORM : MSG_ON_SUBMIT)
            end
          when :custom_action, :bulk_action
            check_form_block(node, send_node)
          end
        end

        def on_numblock(node)
          on_block(node)
        end

        def on_itblock(node)
          on_block(node)
        end

        private

        # `Step#initialize` raises on a blank name — a literal nil/empty/
        # whitespace-only name provably crashes; non-literals can't be
        # proven blank.
        def check_step_name(send_node)
          name = send_node.first_argument
          return unless literal_node?(name)
          return if name.type?(:sym, :str) && !name.value.to_s.strip.empty?

          add_offense(name, severity: :error, message: "`step` requires a non-blank name.")
        end

        def check_form_block(node, send_node)
          display_type = literal_option(send_node, :display_type)
          return unless FORM_DISPLAY_TYPES[send_node.method_name]&.include?(display_type&.to_sym)
          # Only a `form` directly inside the action registers on it — one
          # nested in `cm_section`/`tab` crashes on the wrong entity instead.
          return if node.each_descendant(:any_block).any? do |block|
            block.method?(:form) && parent_block(block.send_node).equal?(node)
          end

          add_offense(send_node.loc.selector, severity: :error, message: format(MSG_MISSING_FORM, type: display_type.inspect))
        end
      end
    end
  end
end
