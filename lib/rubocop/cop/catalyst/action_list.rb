# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `actions` DSL calls:
      # - `only:`/`except:` must list known action names as symbols — string
      #   elements never match, and unknown names are silently dropped; a
      #   string `only:` list leaves the model with zero actions.
      # - `only:` including `:history` on a model without `has_paper_trail`
      #   raises Catalyst::Error on Rails.env.local? and is silently dropped
      #   in production.
      #
      # @example
      #   # bad
      #   actions only: %w[index show]        # strings match nothing — no actions enabled
      #   actions only: %i[index histroy]    # typo silently dropped
      #   actions only: %i[index history]    # model without has_paper_trail
      #
      #   # good
      #   actions only: %i[index show]
      class ActionList < Base
        include Helpers

        MSG_HISTORY = "`actions only:` includes `:history` but the model lacks `has_paper_trail` — raises locally, dropped in production."
        MSG_HISTORY_CONCERN = "`actions only:` includes `:history` but `has_paper_trail` isn't in the model file — verify it isn't declared via an included concern."
        MSG_STRING = "`actions %<option>s:` contains `%<name>s` — action names must be symbols; strings silently match nothing."
        MSG_UNKNOWN = "`actions %<option>s:` contains unknown action `%<name>s` — it is silently dropped."
        MSG_NEEDS_ACTIONS = "`%<name>s` looks up its `Action` at DSL time — `actions` must run first, or the lookup returns nil and `set_values` raises NoMethodError at boot."
        MSG_NON_ARRAY = "`actions %<option>s:` takes an array of symbols — a single `%<kind>s` silently drops every action."
        MSG_MCP_UNKNOWN = "`mcp_actions %<option>s:` contains `%<name>s`, which matches no standard or declared action — it is silently dropped."
        RESTRICT_ON_SEND = %i[actions mcp_actions].freeze
        AR_BASES = %w[ApplicationRecord ActiveRecord::Base].freeze
        MAX_DEPTH = 5

        def on_send(node)
          return unless dsl_call?(node)

          if node.method?(:mcp_actions)
            %i[only except].each { |option| check_mcp_names(node, option) }
            return
          end

          %i[only except].each do |option|
            check_action_names(node, option)
            check_option_shape(node, option)
          end
          check_history(node)
        end

        # `index`/`show`/`new`/`edit`/`destroy` call `Action.find_by` and invoke
        # `set_values` on the result — with no prior `actions` call the lookup
        # returns nil and boot crashes. `dashboard`/`tab`/`custom_action` etc.
        # create their own actions and don't need this ordering.
        def on_block(node)
          send_node = node.send_node
          return unless ::Catalyst::DslConstants::ACTION_LOOKUP_METHODS.include?(send_node.method_name)
          return unless dsl_call?(send_node)
          return if actions_before?(node)

          add_offense(
            send_node.loc.selector,
            severity: :error,
            message: format(MSG_NEEDS_ACTIONS, name: send_node.method_name)
          )
        end

        # The cop reads the model file (and its ancestors) — their contents
        # must feed the result cache or a `has_paper_trail` added later is
        # never noticed.
        def external_dependency_checksum
          return super if @dependency_files.nil? || @dependency_files.empty?

          require "digest"
          Digest::SHA1.hexdigest(@dependency_files.sort.filter_map { |f| File.read(f) if File.exist?(f) }.join)
        end

        private

        # Any `actions` send earlier in the file satisfies the lookup — within
        # one catalyst block statements run in order, and a second `catalyst do`
        # block shares the model's state.
        def actions_before?(block)
          pos = block.loc.expression.begin_pos
          ast = processed_source.ast
          return false unless ast

          candidates = (ast.block_type? ? [ast] : []) + ast.each_descendant(:block).to_a
          candidates.any? do |candidate|
            send_node = candidate.send_node
            next false unless send_node.receiver.nil? && %i[catalyst cm_admin].include?(send_node.method_name)

            candidate.each_descendant(:send).any? do |send|
              send.method?(:actions) && send.receiver.nil? &&
                send.loc.expression.begin_pos < pos
            end
          end
        end

        # `acts &= ([] << only).flatten` — a bare symbol wraps to a one-element
        # array and works; strings/ints intersect to zero actions.
        def check_option_shape(node, option)
          pair = option_pair(node, option)
          return unless pair
          return if pair.value.array_type?
          return if pair.value.sym_type?
          return unless literal_node?(pair.value)

          add_offense(
            pair.value,
            severity: :warning,
            message: format(MSG_NON_ARRAY, option: option, kind: pair.value.type)
          )
        end

        # `Array(only).map(&:to_sym)` intersects with standard actions plus
        # custom/bulk `name:`s declared in the same catalyst block — anything
        # else silently drops out.
        def check_mcp_names(node, option)
          pair = option_pair(node, option)
          return unless pair&.value&.array_type?

          pair.value.children.each do |element|
            next unless element.type?(:sym, :str)
            next if mcp_action_names(node).include?(element.value.to_s)

            add_offense(
              element,
              severity: :warning,
              message: format(MSG_MCP_UNKNOWN, option: option, name: element.source)
            )
          end
        end

        def mcp_action_names(node)
          standard = ::Catalyst::DslConstants::MCP_ALL_ACTIONS.map(&:to_s)
          block = enclosing_catalyst_block(node)
          return standard unless block

          declared = block.each_descendant(:send).filter_map do |send_node|
            next unless %i[custom_action bulk_action].include?(send_node.method_name)
            next unless send_node.receiver.nil?

            literal_option(send_node, :name)&.to_s
          end
          standard + declared
        end

        def check_action_names(node, option)
          pair = option_pair(node, option)
          return unless pair&.value&.array_type?

          pair.value.children.each do |element|
            if element.str_type?
              add_offense(
                element,
                severity: :warning,
                message: format(MSG_STRING, option: option, name: element.source)
              )
            elsif element.sym_type? && !::Catalyst::DslConstants::DEFAULT_ACTION_NAMES.include?(element.value)
              add_offense(
                element,
                severity: :warning,
                message: format(MSG_UNKNOWN, option: option, name: ":#{element.value}")
              )
            end
          end
        end

        def check_history(node)
          pair = option_pair(node, :only)
          return unless pair&.value&.array_type?
          return unless pair.value.children.any? { |child| child.sym_type? && child.value == :history }

          path = processed_source.path
          return unless path&.include?("/concerns/catalyst/")

          model_file = model_file_for_path(path)
          return unless model_file && File.exist?(model_file)
          return unless paper_trail_in_ancestry(model_file) == false

          # `include SomeConcern` can carry `has_paper_trail` — can't resolve
          # concern files statically, so that's a warning, not an error.
          severity = File.read(model_file).match?(/\binclude\b/) ? :warning : :error
          message = (severity == :warning) ? MSG_HISTORY_CONCERN : MSG_HISTORY
          add_offense(pair.value, severity:, message:)
        end

        # app/models/concerns/catalyst/**/foo.rb -> app/models/foo.rb — the
        # `catalyst/` subtree can be nested, so resolve `concerns`'s parent
        # (app/models) rather than counting directory levels.
        def model_file_for_path(path)
          dir = File.dirname(path)
          dir = File.dirname(dir) while File.basename(dir) != "concerns" && dir != File.dirname(dir)
          return unless File.basename(dir) == "concerns"

          File.join(File.dirname(dir), File.basename(path))
        end

        # true — paper_trail found; false — provably absent across the
        # resolvable ancestry; nil — can't prove (unresolvable superclass).
        def paper_trail_in_ancestry(file, depth = 0, seen = {})
          return nil if depth > MAX_DEPTH || seen[file]

          seen[file] = true
          (@dependency_files ||= []) << file
          source = File.read(file)
          return true if source.match?(/\bhas_paper_trail\b/)

          superclass = source[/\bclass\s+[\w:]+?\s*<\s*([\w:]+)/, 1]
          return source.match?(/\bclass\s/) ? false : nil if superclass.nil?
          return false if AR_BASES.include?(superclass)

          parent = lookup_model_file(superclass, File.dirname(file))
          parent ? paper_trail_in_ancestry(parent, depth + 1, seen) : nil
        end

        def lookup_model_file(const_name, models_dir)
          demodulized = const_name.split("::").last
          underscored = demodulized.gsub(/([a-z])([A-Z])/, "\\1_\\2").downcase
          Dir[File.join(models_dir, "**", "#{underscored}.rb")].first
        end
      end
    end
  end
end
