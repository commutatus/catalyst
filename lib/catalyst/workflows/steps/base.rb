module Catalyst
  module Workflows
    module Steps
      # One step of a workflow definition. Subclasses declare their settings with `describe`, check them in #validate
      # (which runs on save and again before every run) and do their work in #call, returning a small hash that is
      # stored on the step run. Stored values are only compared against fixed lists and the model's own DSL objects.
      class Base
        MAX_TEXT_LENGTH = 500
        SCALAR_TYPES = [String, Integer, Float, TrueClass, FalseClass, NilClass].freeze

        class << self
          attr_reader :summary, :settings_help

          def describe(summary, settings_help)
            @summary = summary
            @settings_help = settings_help
          end

          def allowed_settings = ["kind", *settings_help.keys.map(&:to_s)]
        end

        attr_reader :config, :ct_model, :position, :errors

        def initialize(config, ct_model, position)
          @config = config.to_h.deep_stringify_keys
          @ct_model = ct_model
          @position = position
          @errors = []
          reject_unknown_settings
          validate
        end

        def kind = config["kind"]

        def call(_context) = raise(NotImplementedError)

        private

        def validate
        end

        def ar_model = ct_model.ar_model

        def error(message) = errors << "step #{position + 1} (#{kind}): #{message}"

        def reject_unknown_settings
          unknown = config.keys - self.class.allowed_settings
          error("unknown settings #{unknown.to_sentence}; allowed: #{self.class.allowed_settings.drop(1).to_sentence}") if unknown.any?
        end

        def scalar?(value) = SCALAR_TYPES.any? { |type| value.is_a?(type) }

        def text_setting(name, max: MAX_TEXT_LENGTH)
          value = config[name]
          return if value.nil?
          return error("#{name} must be text of at most #{max} characters") unless value.is_a?(String) && value.length <= max

          value
        end

        def integer_setting(name, range:, default:)
          value = config.fetch(name, default)
          return value if value.is_a?(Integer) && range.cover?(value)

          error("#{name} must be a whole number from #{range.min} to #{range.max}")
          default
        end
      end
    end
  end
end
