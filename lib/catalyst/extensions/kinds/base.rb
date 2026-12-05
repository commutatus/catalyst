module Catalyst
  module Extensions
    module Kinds
      # A kind reads one Catalyst::Extension row and builds the action (and sections) the DSL would have built for it.
      # Subclasses declare `permission`, validate the stored settings in #validate and return a
      # Catalyst::Extension::Built from #build. Stored values are only ever compared against fixed lists, column names
      # and the model's own DSL objects; nothing from settings is sent to `send`, `constantize` or SQL fragments.
      class Base
        DEFAULT_ICON = "fa-solid fa-bolt".freeze
        MAX_TEXT_LENGTH = 200
        SCALAR_TYPES = [String, Integer, Float, TrueClass, FalseClass, NilClass].freeze

        class << self
          attr_reader :permission_name, :summary, :settings_help

          # The target model's permission (an action name such as "edit") needed to use, add or remove this kind.
          def permission(name) = @permission_name = name.to_s

          def describe(summary, settings_help) = (@summary, @settings_help = summary, settings_help)
        end

        attr_reader :extension, :ct_model, :settings, :errors

        def initialize(extension, ct_model)
          @extension = extension
          @ct_model = ct_model
          @settings = extension.settings
          @errors = []
          validate
        end

        def build = raise(NotImplementedError)

        private

        def validate
        end

        def error(message) = errors << message

        def ar_model = ct_model.ar_model

        def key = extension.key

        def action_name = extension.action_name

        def path(member:) = [(":id" if member), ROUTE_SEGMENT, key].compact.join("/")

        def icon_name
          icon = settings[:icon].to_s
          Catalyst::Extension::ICON_FORMAT.match?(icon) ? icon : DEFAULT_ICON
        end

        def code_action(name) = ct_model.defined_actions.find { |action| action.name == name.to_s }

        def mark(action)
          action.permission_name = self.class.permission_name
          action.extension_key = key
          action
        end

        def text_setting(name)
          value = settings[name]
          return if value.blank?
          return error("#{name} must be text of at most #{MAX_TEXT_LENGTH} characters") unless value.is_a?(String) && value.length <= MAX_TEXT_LENGTH

          value
        end

        def message_block(text)
          return ->(*) {} if text.blank?

          body = ERB::Util.html_escape(text)
          ->(*) { {body:} }
        end

        # Values must be plain scalars (or lists of them for multi-selects) and valid enum keys, so they are assigned
        # exactly as a submitted edit form would assign them.
        def validate_values(values, allowed_fields)
          return error("values must map field names to values") unless values.is_a?(Hash) && values.size.between?(1, 20)

          values.each do |name, value|
            form_field = allowed_fields[name.to_s]
            next error("#{name} is not a field on the #{ct_model.name} edit form") if form_field.nil?

            array = FieldAllowlist::ARRAY_INPUT_TYPES.include?(form_field.input_type.to_sym)
            valid = array ? value.is_a?(Array) && value.all? { |item| scalar?(item) } : scalar?(value)
            next error("#{name} must be #{array ? "a list of plain values" : "a plain value"}") unless valid

            enum = ar_model.defined_enums[name.to_s]
            error("#{name} must be one of #{enum.keys.to_sentence}") if enum && !Array(value).all? { |item| enum.key?(item.to_s) }
          end
        end

        def scalar?(value) = SCALAR_TYPES.any? { |type| value.is_a?(type) }

        # condition: {column => value or [values]}; the action shows only for records matching all of them.
        def condition_block
          condition = settings[:condition]
          return ->(_record) { true } if condition.blank?

          checks = condition.to_h.transform_keys(&:to_s).transform_values { |value| Array(value).map(&:to_s) }
          ->(record) { record.nil? || checks.all? { |column, values| values.include?(record.read_attribute(column).to_s) } }
        end

        def validate_condition
          condition = settings[:condition]
          return if condition.blank?
          return error("condition must map column names to values") unless condition.is_a?(Hash) && condition.size <= 5

          readable = FieldAllowlist.readable_columns(ar_model)
          condition.each do |column, value|
            error("condition column #{column} is not a readable column of #{ct_model.name}") unless readable.include?(column.to_s)
            error("condition for #{column} must be a value or a list of values") unless Array(value).all? { |item| scalar?(item) }
          end
        end
      end
    end
  end
end
