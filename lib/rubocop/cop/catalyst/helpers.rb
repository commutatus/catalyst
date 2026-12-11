# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Shared AST helpers for catalyst DSL cops.
      #
      # Every cop only fires on calls nested inside a `catalyst do ... end`
      # block, so method names like `filter` or `sort` used elsewhere in host
      # app code never produce false positives.
      module Helpers # rubocop:disable Metrics/ModuleLength
        # Nested constructs inside `catalyst` that hold request-time code, not
        # declarations: `on_submit` handlers, non-form action bodies (the engine
        # only yields them for form display types), option lambdas like
        # `display_if:`, and methods that stash blocks for later (`define_method`).
        CODE_CONTEXT_METHODS = ::Catalyst::DslConstants::PAYLOAD_BLOCK_METHODS.freeze
        DSL_LAMBDA_OPTIONS = %i[dynamic_fields].freeze

        # Blocks on these methods run immediately while keeping `self` — calls
        # inside are still DSL, e.g. `FIELDS.each { |f| column f }` or
        # `statuses.each_key { |s| field s }`.
        EAGER_ITERATORS = %i[
          each map collect flat_map filter_map select find_all reject find detect
          inject reduce each_with_index each_with_object each_cons each_slice
          each_key each_value each_pair each_entry reverse_each sort_by sort
          group_by count partition grep min_by max_by find_index index_by
          index_with take_while drop_while chunk_while slice_when sum tally
          tap then yield_self times upto downto step all? any? none? one? cycle
        ].freeze

        # `define_method`/`define_singleton_method`/`at_exit` store the block —
        # calls inside are request-time code on a different self.
        DEFERRED_METHODS = %i[define_method define_singleton_method at_exit].freeze
        LITERAL_TYPES = %i[sym str int float array hash true false nil].freeze

        private

        def dsl_call?(node)
          node.receiver.nil? && inside_catalyst_block?(node) && !inside_code_context?(node)
        end

        def inside_catalyst_block?(node)
          !enclosing_catalyst_block(node).nil?
        end

        def inside_code_context?(send_node)
          catalyst_block = enclosing_catalyst_block(send_node)
          return true unless catalyst_block

          send_node.each_ancestor do |ancestor|
            break if ancestor.equal?(catalyst_block)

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
        # Only `section`, `show_section` and `row` accept the option.
        def dsl_evaluated_lambda?(block)
          parent = block.parent
          return false unless parent&.pair_type? && parent.key.sym_type? && DSL_LAMBDA_OPTIONS.include?(parent.key.value)

          %i[section show_section row].include?(parent.each_ancestor(:send).first&.method_name)
        end

        # The nearest enclosing DSL-parent block that isn't the send's own
        # dispatch — the entity context the call actually evaluates in.
        # `step "x" do ... end` inside `new` → the `new` block, not the `step`
        # block itself. Non-DSL blocks (eager iterators like `FIELDS.each`,
        # lambdas) keep `self`, so they're transparent for this purpose.
        def parent_block(node)
          node.each_ancestor(:any_block).find do |block|
            send = block.send_node
            next false if send.equal?(node)

            send.receiver.nil? && ::Catalyst::DslConstants::DSL_PARENT_BLOCKS.include?(send.method_name)
          end
        end

        # Block-carrying and bare sends inside a statement, descending
        # transparent wrappers (`begin`, `if`/`else` arms, `rescue`, etc.) —
        # `if flag; index do ... end; end` still runs an action block.
        # Eager-iterator bodies also run inline (`[a].each { index do… }`),
        # so their statements count as siblings too.
        def statement_sends(stmt)
          return [] unless stmt.is_a?(RuboCop::AST::Node)

          if stmt.any_block_type?
            send_node = stmt.send_node
            return [send_node] unless eager_iterator?(send_node)

            body = stmt.body
            return [send_node] unless body

            statements = body.begin_type? ? body.children : [body]
            return [send_node] + statements.flat_map { |child| statement_sends(child) }
          end
          return [stmt] if stmt.send_type?

          stmt.children.select { |child| child.is_a?(RuboCop::AST::Node) }.flat_map { |child| statement_sends(child) }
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
            path << [ancestor.object_id, ancestor.children.index { |c| c.equal?(child) }] if %i[if case case_match and or rescue].include?(ancestor.type)
            child = ancestor
          end
          path
        end

        # Calls on different arms of one conditional can't collide; a call
        # outside the conditional (before or after it) can run alongside
        # either arm, and same-arm calls always meet.
        def branch_compatible?(path_a, path_b)
          arms_b = path_b.to_h
          path_a.none? { |node_id, arm| arms_b.key?(node_id) && arms_b[node_id] != arm }
        end

        def enclosing_catalyst_block(node)
          node.each_ancestor(:any_block).find do |block|
            block.receiver.nil? && %i[catalyst cm_admin].include?(block.method_name)
          end
        end

        # The enclosing DSL block method that determines the eval context —
        # skipping non-DSL blocks like `FIELDS.each { column f }` which keep
        # `self` and still evaluate as declarations on the outer context.
        # `:_top` = directly under `catalyst do`.
        def context_method(send_node)
          send_node.each_ancestor(:any_block) do |ancestor|
            send = ancestor.send_node
            next if send.equal?(send_node) || send.receiver

            # `section "x", dynamic_fields: ->(r) { field :y }` — the lambda is
            # instance_eval'd on the section; its contents see the section
            # context even though `section` here has no do-block.
            if %i[lambda proc].include?(send.method_name) && dsl_evaluated_lambda?(ancestor)
              declaring = ancestor.parent.each_ancestor(:send).first
              return declaring&.method_name
            end
            next unless ::Catalyst::DslConstants::DSL_PARENT_BLOCKS.include?(send.method_name)

            return :_top if %i[catalyst cm_admin].include?(send.method_name)

            return send.method_name
          end
          :_top
        end

        def options_hash(node)
          node.arguments.reverse_each.find(&:hash_type?) # rubocop:disable Style/ReverseFind -- rfind requires Ruby >= 4.0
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
          return if last_splat_index && options.children.index { |c| c.equal?(pair) } < last_splat_index

          pair
        end

        # Literal value of an option (`:sym` or `"str"`), or nil when the option
        # is absent or holds a non-literal (const, method call, variable) value.
        def literal_option(node, key)
          value = option_pair(node, key)&.value
          return unless value&.type?(:sym, :str)

          value.value
        end

        # Like literal_option but only for symbols — the engine's
        # `%i[form_page form_modal].include?(display_type)` never matches a
        # String, so string "form_modal" is NOT a form dispatch.
        def sym_literal_option(node, key)
          value = option_pair(node, key)&.value
          value.value if value&.sym_type?
        end

        # Node types holding values a cop can evaluate — consts, method calls,
        # variables and interpolations can't be, so they are never flagged.

        # True when a statement that routes through `@current_action` can run
        # after `node` within the enclosing block body. Walks up through
        # `if`/`begin` wrappers — a mutator inside an `if` still leaks when the
        # `if` has siblings. A block whose send IS `node` doesn't stop the
        # walk: the mutator repoints `@current_action` on entry, so followers
        # of the block statement misroute the same way.
        def routed_follower?(node)
          current = node
          while (parent = current.parent)
            if parent.begin_type?
              followers = parent.children.drop_while { |child| !child.equal?(current) }.drop(1)
              return true if followers.any? { |follower| routed_statement?(follower) }
            end
            return false if parent.def_type? || parent.defs_type?
            return false if parent.any_block_type? && !parent.send_node.equal?(current)

            current = parent
          end
          false
        end

        # A statement routes when it's a DSL call that reads `@current_action`;
        # assignments and literals are inert, and control-flow wrappers can run
        # routed calls.
        def routed_statement?(node)
          node = node.send_node if node.block_type? || node.numblock_type? || node.itblock_type?
          return false if node.assignment? || literal_node?(node)
          return !::Catalyst::DslConstants::NON_ROUTING_METHODS.include?(node.method_name) if node.call_type?

          true
        end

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
