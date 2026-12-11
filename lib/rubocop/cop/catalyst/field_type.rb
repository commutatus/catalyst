# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks `field_type:` and association options on `column` and `field`
      # DSL calls. Mirrors the boot-time validation in
      # `Catalyst::Models::Utils::FieldTypeValidation` and
      # `Catalyst::Models::Utils::Associations`.
      #
      # @example
      #   # bad
      #   column :status, field_type: :badeg
      #   field :short_code, field_type: :association, association_name: "currency"
      #
      #   # good
      #   column :status, field_type: :badge
      #   field :short_code, field_type: :association,
      #     association_name: "currency", association_type: "belongs_to"
      class FieldType < Base
        include Helpers

        MSG_INVALID = "Unknown field type `%<type>s`."
        MSG_ASSOCIATION = "`field_type: :association` requires %<missing>s."
        MSG_POLY_SHAPE = "`association_type: :polymorphic` requires an array-of-hash field name."
        MSG_SCALAR_SHAPE = "`association_type: %<type>s` requires a String or Symbol field name."
        MSG_ARITY = "`%<method>s` accepts a field name and an options hash only."
        MSG_OPTIONS = "Options must be a hash."
        DSL_METHODS = %i[column field].freeze
        ASSOCIATION_OPTIONS = %i[association_name association_type].freeze
        RESTRICT_ON_SEND = DSL_METHODS

        def on_send(node)
          return unless DSL_METHODS.include?(node.method_name)
          return unless dsl_call?(node)

          check_call_shape(node)
          check_field_type(node)
          check_association_options(node) if literal_option(node, :field_type).to_s == "association"
        end

        private

        def check_call_shape(node)
          args = node.arguments.reject(&:block_pass_type?)
          return add_offense(node, message: format(MSG_ARITY, method: node.method_name)) if args.size > 2

          options = args[1]
          add_offense(options, message: MSG_OPTIONS) if options && literal_node?(options) && !options.hash_type?
        end

        # `key?(:field_type)` gates inference, but the send-loop skips nil —
        # the field keeps its `:string` default and passes validation. Only
        # non-nil literals can fail `VALID_FIELD_TYPES`.
        def check_field_type(node)
          value = option_pair(node, :field_type)&.value
          return unless literal_node?(value)
          return if value.nil_type?
          return if value.type?(:sym, :str) && ::Catalyst::DslConstants::FIELD_TYPES.include?(value.value.to_sym)

          add_offense(value, message: format(MSG_INVALID, type: value.source))
        end

        def check_association_options(node)
          # Runtime checks `.nil?` — an explicit `association_name: nil` pair
          # still raises. Non-literal values can't be proven absent.
          missing = ASSOCIATION_OPTIONS.reject do |key|
            pair = option_pair(node, key)
            pair && !pair.value.nil_type?
          end
          unless missing.empty?
            missing_str = missing.map { |key| "`#{key}:`" }.join(" and ")
            add_offense(node, message: format(MSG_ASSOCIATION, missing: missing_str))
          end

          check_association_shape(node)
        end

        # Mirrors `validation_for_association`: polymorphic needs an
        # array-of-hash `field_name`, belongs_to/has_one need a String or
        # Symbol — only checked when both are provable literals. The
        # `field_name:` option overrides the positional arg (the options
        # `send` loop runs before validation).
        def check_association_shape(node)
          type = literal_option(node, :association_type)&.to_s
          name = effective_field_name(node)
          return unless name

          case type
          when "polymorphic"
            if name.array_type?
              bad = name.children.any? { |element| literal_node?(element) && !element.hash_type? }
              add_offense(name, message: MSG_POLY_SHAPE) if bad
            elsif literal_node?(name)
              add_offense(name, message: MSG_POLY_SHAPE)
            end
          when "belongs_to", "has_one"
            add_offense(name, message: format(MSG_SCALAR_SHAPE, type: type)) if literal_node?(name) && !name.type?(:sym, :str)
          end
        end

        def effective_field_name(node)
          pair = effective_option_pair(node, :field_name)
          return node.first_argument unless pair && !pair.value.nil_type?

          pair.value
        end
      end
    end
  end
end
