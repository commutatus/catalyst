module Catalyst
  class BotRequestPayloadRedactor
    REDACTED = "[REDACTED]".freeze
    TOOL_RESULT_TYPES = %w[function_call_output tool_result].freeze
    RESULT_KEYS = %w[content output].freeze

    def self.call(payload) = redact(payload.as_json)

    def self.redact(value)
      case value
      when Array then value.map { |item| redact(item) }
      when Hash
        return value.to_h { |key, item| [key, RESULT_KEYS.include?(key) ? REDACTED : item] } if tool_result?(value)

        value.transform_values { |item| redact(item) }
      else value
      end
    end

    def self.tool_result?(value)
      value["role"] == "tool" || TOOL_RESULT_TYPES.include?(value["type"])
    end

    private_class_method :redact, :tool_result?
  end
end
