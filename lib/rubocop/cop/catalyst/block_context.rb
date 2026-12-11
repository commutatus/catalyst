# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks that DSL calls appear only in contexts the engine supports, and
      # that form-type actions declare a `form` block. Mirrors boot-time raises
      # (`Step`, `form`/`on_submit`, NoMethodError on the wrong entity) and
      # silent no-ops (`page_title` et al. with no current action).
      #
      # @example
      #   # bad — step outside new/edit raises at boot
      #   index do
      #     step "Details" do
      #     end
      #   end
      #
      #   # bad — form action without a form block crashes at boot
      #   index do
      #     custom_action name: "assign", display_type: :form_modal, verb: :post do
      #       on_submit do
      #         record
      #       end
      #     end
      #   end
      #
      #   # good
      #   new do
      #     step "Details" do
      #       section "" do
      #         form_field :name
      #       end
      #     end
      #   end
      class BlockContext < Base
        include Helpers

        MSG_CONTEXT = "`%<method>s` can only be used inside %<parents>s."
        MSG_TOP_NEEDS_ACTION = "`%<method>s` reads the current action — no preceding action block leaves it nil, crashing at boot."
        MSG_CONTEXT_WARNING = "`%<method>s` %<context>s silently attaches to an unintended action or is ignored — declare it inside the action block it belongs to."
        MSG_MISROUTE = "`%<method>s` leaves `@current_action` pointing at its own action — calls after it %<context>s attach to `%<method>s`, not %<parent>s."
        MSG_ENTITY_CRASH = "`%<method>s` is not defined on the object `%<context>s` evaluates on — it raises NoMethodError at boot."
        MSG_STEP_NAME = "`step` requires a non-blank name."
        MSG_FORM_DISPLAY_TYPE = "`%<method>s` is only defined when the action's `display_type` is a form type."
        MSG_DEAD_BLOCK = "`%<method>s` does not accept a block — it is silently dropped at boot."
        MSG_MISSING_FORM = "A `display_type: %<type>s` action requires a `form` block."
        MSG_MISSING_ON_SUBMIT = "A `display_type: %<type>s` action requires an `on_submit` block — its code crashes when submitted."
        MSG_MISSING_BLOCK = "`%<method>s` requires a block — the engine yields unconditionally and raises LocalJumpError at boot."

        # `bulk_action` yields only for :form_modal; `custom_action` also yields
        # for :form_page — matching the engine's per-method branches.
        FORM_DISPLAY_TYPES = {
          custom_action: ::Catalyst::DslConstants::FORM_DISPLAY_TYPES.to_a.freeze,
          bulk_action: %i[form_modal].freeze
        }.freeze

        # Block-carrying `on_submit` sends are skipped by the on_send guard and
        # handled in on_block; bare ones are flagged here.
        RESTRICT_ON_SEND = ::Catalyst::DslConstants::CONTEXT_PARENTS.keys.freeze

        # `send` nodes carrying a block are handled in on_block — checking
        # them here too would double-report. A bare statement inside a block
        # body also has a block parent, so compare against the block's send.
        def on_send(node)
          return unless dsl_call?(node)
          return if node.parent&.any_block_type? && node.parent.send_node.equal?(node)

          method = node.method_name
          check_context(node) if ::Catalyst::DslConstants::CONTEXT_PARENTS.key?(method)
          check_missing_form(node) if %i[custom_action bulk_action].include?(method)
          check_required_block(node)
        end

        def on_block(node)
          send_node = node.send_node

          # `form`/`on_submit` inside a non-form action's *code* block still
          # crash — the singleton methods are only defined for form types, and
          # the code-context guard would otherwise swallow the send.
          unless dsl_call?(send_node)
            check_form_display_type(node, send_node) if %i[form on_submit].include?(send_node.method_name)
            return
          end

          method = send_node.method_name
          check_context(send_node) if ::Catalyst::DslConstants::CONTEXT_PARENTS.key?(method)
          check_dead_block(send_node)
          check_step_name(send_node) if method == :step
          check_form_display_type(node, send_node) if %i[form on_submit].include?(method)
          check_missing_form_block(node, send_node) if %i[custom_action bulk_action].include?(method)
        end

        def on_numblock(node)
          on_block(node)
        end

        def on_itblock(node)
          on_block(node)
        end

        private

        # Placement is checked against the *direct* parent block, not just any
        # ancestor — `step` inside `section` inside `new` still evaluates on
        # the Section entity and raises NoMethodError at boot.
        def check_context(send_node)
          method = send_node.method_name
          allowed = ::Catalyst::DslConstants::CONTEXT_PARENTS[method]
          parent_method = context_method(send_node)

          if ::Catalyst::DslConstants::TOP_NEEDS_PRIOR_ACTION.include?(method)
            anchor = prior_action_anchor(send_node, parent_method)
            if anchor
              return if preceding_action_sibling?(anchor)

              return add_offense(
                send_node.loc.selector,
                severity: :error,
                message: format(MSG_TOP_NEEDS_ACTION, method: method)
              )
            end
          end

          # The hazard is statements after the mutator attaching to the wrong
          # action, which applies even inside a documented parent — warn
          # whenever a routed call can follow it in the block. With only
          # non-routing followers it can't misroute, so a mutator tolerated in
          # this context escapes the parents check entirely.
          warning_contexts = ::Catalyst::DslConstants::CONTEXT_WARNING_PARENTS[method]
          if warning_contexts &&
              ::Catalyst::DslConstants::MODEL_EVAL_CONTEXTS.include?(parent_method)
            if mutator_swaps_action?(method, send_node, parent_method) && routed_follower?(send_node)
              return add_offense(
                send_node.loc.selector,
                severity: :warning,
                message: format(MSG_MISROUTE, method: method, context: context_description(parent_method),
                  parent: (parent_method == :_top) ? "the enclosing action" : "`#{parent_method}`")
              )
            end
            return if warning_contexts.include?(parent_method)
          end

          return if allowed.include?(parent_method)

          if ::Catalyst::DslConstants::CONTEXT_WARNINGS.include?(method)
            if ::Catalyst::DslConstants::ENTITY_CONTEXTS.include?(parent_method)
              add_offense(
                send_node.loc.selector,
                severity: :error,
                message: format(MSG_ENTITY_CRASH, method: method, context: parent_method)
              )
            else
              add_offense(
                send_node.loc.selector,
                severity: :warning,
                message: format(MSG_CONTEXT_WARNING, method: method, context: context_description(parent_method))
              )
            end
          else
            add_offense(
              send_node.loc.selector,
              severity: :error,
              message: format(MSG_CONTEXT, method: method, parents: parent_list(allowed))
            )
          end
        end

        # `custom_action`/`bulk_action` repoint `@current_action` only for
        # their form display types — any other display type registers the
        # action without touching the slot. `tab` only swaps when it registers
        # a named action — a blank `action_name` looks up "show", which is a
        # no-op inside `show` but a swap anywhere else. The remaining action
        # blocks always swap, except nested in themselves (`index` inside
        # `index` resolves to the same action).
        def mutator_swaps_action?(method, send_node, parent_method)
          case method
          when :custom_action, :bulk_action
            form_display_type?(send_node)
          when :tab
            action_name = send_node.arguments[1]
            return false unless action_name
            return true unless literal_node?(action_name) && action_name.value.to_s.strip.empty?

            parent_method != :show
          else
            method != parent_method
          end
        end

        # The nil-`@current_action` hazard exists under `catalyst do` top
        # level — and inside a top-level `action_group`, which yields on the
        # model without setting the slot. Any other enclosing action block
        # leaves it set, so the check anchors at the outermost consecutive
        # `action_group` send.
        def prior_action_anchor(send_node, parent_method)
          return send_node if parent_method == :_top
          return nil unless parent_method == :action_group

          anchor = parent_block(send_node)&.send_node
          anchor = parent_block(anchor)&.send_node while anchor && context_method(anchor) == :action_group
          anchor if anchor && context_method(anchor) == :_top
        end

        # `index`/`show`/etc. leave `@current_action` set when they finish, so
        # a top-level action-declaring call works iff one already ran. A
        # `custom_action`/`bulk_action` only leaves it set when its
        # `display_type` repoints — `:modal`/`:button`/etc. register without
        # touching the slot.
        def preceding_action_sibling?(send_node)
          body = enclosing_catalyst_block(send_node)&.body
          return false unless body

          statements = body.begin_type? ? body.children : [body]
          statements.any? do |stmt|
            next false unless stmt.loc.expression.begin_pos < send_node.loc.expression.begin_pos

            statement_sends(stmt).any? do |send|
              next false unless send.receiver.nil? &&
                ::Catalyst::DslConstants::PRIOR_ACTION_METHODS.include?(send.method_name)

              %i[custom_action bulk_action].include?(send.method_name) ? form_display_type?(send) : true
            end
          end
        end

        def context_description(parent_method)
          (parent_method == :_top) ? "at the top level of `catalyst do`" : "inside `#{parent_method}`"
        end

        def parent_list(allowed)
          labels = allowed.map { |p| (p == :_top) ? "the top level of `catalyst do`" : "`#{p}`" }
          return labels.first if labels.size == 1

          "#{labels[0..-2].join(", ")} or #{labels[-1]}"
        end

        # The engine `yield`s unconditionally for form display types — a
        # blockless form action crashes with LocalJumpError at boot. Only
        # symbols form-dispatch; a string `display_type` stores the block as
        # request-time code (flagged separately by the enum check).
        def check_missing_form(node)
          return unless FORM_DISPLAY_TYPES[node.method_name]&.include?(sym_literal_option(node, :display_type))
          return if node.block_node || node.arguments.any?(&:block_pass_type?)

          display_type = literal_option(node, :display_type)
          add_offense(node.loc.selector, severity: :error, message: format(MSG_MISSING_FORM, type: display_type.inspect))
        end

        # `form`/`on_submit` are defined on the action only for form display
        # types — under a `display_type: :page` action the calls raise.
        def check_form_display_type(_node, send_node)
          parent = parent_block(send_node)&.send_node
          return unless %i[custom_action bulk_action].include?(parent&.method_name)

          display_type = literal_option(parent, :display_type)
          return if display_type.nil? # non-literal or absent — can't prove
          return if FORM_DISPLAY_TYPES[parent.method_name]&.include?(sym_literal_option(parent, :display_type))

          add_offense(
            send_node.loc.selector,
            severity: :error,
            message: format(MSG_FORM_DISPLAY_TYPE, method: send_node.method_name)
          )
        end

        def check_dead_block(send_node)
          return unless ::Catalyst::DslConstants::DEAD_BLOCK_METHODS.include?(send_node.method_name)

          add_offense(
            send_node.loc.selector,
            severity: :warning,
            message: format(MSG_DEAD_BLOCK, method: send_node.method_name)
          )
        end

        # `Step#initialize` raises only on a *blank* name — `5.blank?` is
        # false, so numbers and arrays are legal. Flag provably-blank
        # literals only.
        def check_step_name(send_node)
          name = send_node.first_argument
          return unless literal_node?(name)

          blank = name.nil_type? || name.false_type? ||
            (name.type?(:sym, :str) && name.value.to_s.strip.empty?) ||
            (name.array_type? && name.children.empty?) ||
            (name.hash_type? && name.pairs.empty?)
          return unless blank

          add_offense(name, severity: :error, message: MSG_STEP_NAME)
        end

        # Only a `form`/`on_submit` directly inside the action registers on it
        # — one nested in `section`/`tab` crashes on the wrong entity instead.
        # `on_submit` nested inside the action's `form` block is legal (form
        # yields with `self` on the model).
        def check_missing_form_block(node, send_node)
          display_type = literal_option(send_node, :display_type)
          return unless FORM_DISPLAY_TYPES[send_node.method_name]&.include?(sym_literal_option(send_node, :display_type))

          present = node.each_descendant(:any_block).select do |block|
            next false unless %i[form on_submit].include?(block.method_name)

            parent = parent_block(block.send_node)
            parent.equal?(node) ||
              (block.method?(:on_submit) && parent&.send_node&.method?(:form) &&
                parent_block(parent.send_node).equal?(node))
          end.map(&:method_name)

          unless present.include?(:form)
            add_offense(send_node.loc.selector, severity: :error, message: format(MSG_MISSING_FORM, type: display_type.inspect))
          end
          unless present.include?(:on_submit)
            add_offense(send_node.loc.selector, severity: :error, message: format(MSG_MISSING_ON_SUBMIT, type: display_type.inspect))
          end
        end

        # `yield`/`instance_eval(&)` is unguarded — a blockless call raises
        # LocalJumpError at boot. A `&blk` block-pass counts as a block.
        def check_required_block(node)
          return unless ::Catalyst::DslConstants::BLOCK_REQUIRED_METHODS.include?(node.method_name)
          return if node.block_node || node.arguments.any?(&:block_pass_type?)

          add_offense(node.loc.selector, severity: :error, message: format(MSG_MISSING_BLOCK, method: node.method_name))
        end
      end
    end
  end
end
