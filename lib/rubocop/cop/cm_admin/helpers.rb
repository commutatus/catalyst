# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # Shared AST helpers for cm-admin DSL cops.
      #
      # Every cop only fires on calls nested inside a `cm_admin do ... end`
      # block, so method names like `filter` or `sort` used elsewhere in host
      # app code never produce false positives.
      module Helpers # rubocop:disable Metrics/ModuleLength
        # Nested constructs inside `cm_admin` that hold request-time code, not
        # declarations: `on_submit` handlers, non-form action bodies (the engine
        # only yields them for form display types), option lambdas like
        # `display_if:`, and methods that stash blocks for later (`define_method`).
        CODE_CONTEXT_METHODS = %i[on_submit].freeze
        DSL_LAMBDA_OPTIONS = %i[dynamic_fields].freeze

        # Blocks on these methods run immediately while keeping `self` — calls
        # inside are still DSL, e.g. `FIELDS.each { |f| column f }`.
        EAGER_ITERATORS = %i[
          each map collect flat_map filter_map select reject find detect
          inject reduce each_with_index each_with_object each_cons each_slice
          reverse_each sort_by group_by count tap then yield_self times upto
          downto step
        ].freeze

        # `define_method`/`define_singleton_method`/`at_exit` store the block —
        # calls inside are request-time code on a different self.
        DEFERRED_METHODS = %i[define_method define_singleton_method at_exit].freeze
        LITERAL_TYPES = %i[sym str int float array hash true false nil].freeze

        private

        def dsl_call?(node)
          node.receiver.nil? && inside_cm_admin_block?(node) && !inside_code_context?(node)
        end

        def inside_cm_admin_block?(node)
          !enclosing_cm_admin_block(node).nil?
        end

        def inside_code_context?(send_node)
          cm_admin_block = enclosing_cm_admin_block(send_node)
          return true unless cm_admin_block

          send_node.each_ancestor do |ancestor|
            break if ancestor.equal?(cm_admin_block)

            case ancestor.type
            when :block, :numblock, :itblock
              next if ancestor.send_node.equal?(send_node)
              return true if code_context_block?(ancestor)
            when :def, :defs, :sclass, :class, :module
              return true
            end
          end
          false
        end

        def code_context_block?(block)
          send = block.send_node
          return true if DEFERRED_METHODS.include?(send.method_name)
          return !eager_iterator?(send) if send.receiver
          return true if CODE_CONTEXT_METHODS.include?(send.method_name)
          return !dsl_evaluated_lambda?(block) if %i[lambda proc].include?(send.method_name)

          %i[custom_action bulk_action].include?(send.method_name) && !form_display_type?(send)
        end

        # `receiver.method { }` keeps `self`, so DSL calls inside still dispatch
        # on the eval receiver — unless the chain defers (`x.lazy.map`).
        def eager_iterator?(send)
          return false unless EAGER_ITERATORS.include?(send.method_name)

          receiver = send.receiver
          while receiver&.send_type?
            return false if receiver.method?(:lazy)

            receiver = receiver.receiver
          end
          true
        end

        # `custom_action` yields for :form_page/:form_modal; `bulk_action` only
        # yields for :form_modal — dsl_method.rb branches per method.
        def form_display_type?(send)
          pair = effective_option_pair(send, :display_type)
          return false unless pair&.value&.sym_type?

          form_types = send.method?(:bulk_action) ? %i[form_modal] : %i[form_modal form_page]
          form_types.include?(pair.value.value)
        end

        # `dynamic_fields:` lambdas are instance_eval'd on the section — their
        # contents are real declarations, unlike every other option lambda.
        # Only `cm_section` accepts the option.
        def dsl_evaluated_lambda?(block)
          parent = block.parent
          return false unless parent&.pair_type? && parent.key.sym_type? && DSL_LAMBDA_OPTIONS.include?(parent.key.value)

          parent.each_ancestor(:send).first&.method?(:cm_section)
        end

        # The nearest enclosing block that isn't the send's own dispatch —
        # the entity context the call actually evaluates in. `step "x" do ... end`
        # inside `cm_new` → the `cm_new` block, not the `step` block itself.
        def parent_block(node)
          node.each_ancestor(:any_block).find { |block| !block.send_node.equal?(node) }
        end

        # `if`/`else` branches are mutually exclusive — declarations on
        # different arms of one conditional can't both run (dynamic_fields
        # lambdas do this deliberately to vary a section's shape). The branch
        # path records which arm of each enclosing conditional the call is on.
        def branch_path(send_node, block)
          path = []
          child = send_node
          send_node.each_ancestor do |ancestor|
            break if ancestor.equal?(block)

            # `equal?` (identity), not `==` — Array#index matches structurally,
            # so two identical sends on different arms would resolve to the
            # same child position and look like one branch.
            path << [ancestor.object_id, ancestor.children.index { |c| c.equal?(child) }] if %i[if case case_match].include?(ancestor.type)
            child = ancestor
          end
          path
        end

        def enclosing_cm_admin_block(node)
          node.each_ancestor(:any_block).find do |block|
            block.receiver.nil? && block.method?(:cm_admin)
          end
        end

        def options_hash(node)
          node.arguments.reverse_each.find(&:hash_type?)
        end

        # `foo(opts..., &blk)` puts the options hash before the block-pass arg,
        # so the last hash argument is the options hash, not `last_argument`.
        def option_pair(node, key)
          options = options_hash(node)
          return unless options

          options.pairs.find do |pair|
            pair.key.sym_type? && pair.key.value == key
          end
        end

        # A `**opts` splat may supply or override keys — presence and exact
        # values can't be proven, so required-option checks must stay silent.
        def kwsplat_options?(node)
          options_hash(node)&.each_descendant(:kwsplat)&.any?
        end

        # An explicit pair after a `**opts` splat wins in Ruby's merge order;
        # a pair before it can be overridden — only the former is checkable.
        def effective_option_pair(node, key)
          options = options_hash(node)
          return unless options

          pair = options.pairs.find do |p|
            p.key.sym_type? && p.key.value == key
          end
          return unless pair

          last_splat_index = options.children.rindex(&:kwsplat_type?)
          return if last_splat_index && options.children.index(pair) < last_splat_index

          pair
        end

        # Literal value of an option (`:sym` or `"str"`), or nil when the option
        # is absent or holds a non-literal (const, method call, variable) value.
        def literal_option(node, key)
          value = option_pair(node, key)&.value
          return unless value&.type?(:sym, :str)

          value.value
        end

        # Node types holding values a cop can evaluate — consts, method calls,
        # variables and interpolations can't be, so they are never flagged.

        def literal_node?(node)
          node && LITERAL_TYPES.include?(node.type)
        end

        def nil_or_false?(node)
          node && %i[nil false].include?(node.type)
        end

        # Truthy per the engine's `if options[:x]` checks: any literal except
        # nil/false counts as set.
        def truthy_literal_option?(node, key)
          value = option_pair(node, key)&.value
          literal_node?(value) && !nil_or_false?(value)
        end
      end
    end
  end
end
