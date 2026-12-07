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
        MAX_MATCHED_COLUMNS = 5
        MAX_VALUES = 20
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

        def label = extension.label

        def action_name = extension.action_name

        def code_action(name) = ct_model.defined_actions.find { |action| action.name == name.to_s }

        def allowed_fields = @allowed_fields ||= FieldAllowlist.form_fields(ct_model)

        def fixed_values = settings[:values].to_h.transform_keys(&:to_s)

        def action_attributes(member:)
          {name: action_name, display_name: label, model_name: ct_model.name, path: path(member:), icon_name:}
        end

        def path(member:) = [(":id" if member), ROUTE_SEGMENT, key].compact.join("/")

        def icon_name
          icon = settings[:icon].to_s
          Catalyst::Extension::ICON_FORMAT.match?(icon) ? icon : DEFAULT_ICON
        end

        def confirm_modal
          {title: label, description: settings[:confirm].presence || "Are you sure?", confirmation_text: "Confirm"}
        end

        def message_block(text)
          return ->(*) {} if text.blank?

          body = ERB::Util.html_escape(text)
          ->(*) { {body:} }
        end

        # Marks the action as an extension, so it is checked against the kind's permission instead of its own name.
        def built(action, fields = nil)
          action.permission_name = self.class.permission_name
          action.extension_key = key
          Catalyst::Extension::Built.new(action, fields)
        end

        # Code blocks run inside the request, so the scope is resolved there for the current user.
        def policy_scope = Catalyst::Authorization.policy_scope(ct_model.name, action_name, ar_model)

        def validate_text(name)
          value = settings[name]
          return if value.blank? || (value.is_a?(String) && value.length <= MAX_TEXT_LENGTH)

          error("#{name} must be text of at most #{MAX_TEXT_LENGTH} characters")
        end

        # Values must be plain scalars (or lists of them for multi-selects) and valid enum keys, so they are assigned
        # exactly as a submitted edit form would assign them.
        def validate_values
          values = settings[:values]
          return error("values must map field names to values") unless values.is_a?(Hash) && values.size.between?(1, MAX_VALUES)

          values.each do |name, value|
            form_field = allowed_fields[name.to_s]
            next error("#{name} is not a field on the #{ct_model.name} edit form") if form_field.nil?

            list = FieldAllowlist.array_input?(form_field)
            valid = list ? value.is_a?(Array) && value.all? { |item| scalar?(item) } : scalar?(value)
            next error("#{name} must be #{list ? "a list of plain values" : "a plain value"}") unless valid

            enum = ar_model.defined_enums[name.to_s]
            error("#{name} must be one of #{enum.keys.to_sentence}") if enum && !Array(value).all? { |item| enum.key?(item.to_s) }
          end
        end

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
          return error("condition must map column names to values") unless column_map?(condition)

          condition.each do |column, value|
            error("condition column #{column} is not a readable column of #{ct_model.name}") unless readable_column?(ar_model, column)
            error("condition for #{column} must be a value or a list of values") unless scalar_or_list?(value)
          end
        end

        def column_map?(value) = value.is_a?(Hash) && value.size <= MAX_MATCHED_COLUMNS

        def readable_column?(source, column) = FieldAllowlist.readable_columns(source).include?(column.to_s)

        def scalar?(value) = SCALAR_TYPES.any? { |type| value.is_a?(type) }

        def scalar_or_list?(value) = Array(value).all? { |item| scalar?(item) }
      end
    end
  end
end
