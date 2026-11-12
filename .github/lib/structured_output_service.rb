# frozen_string_literal: true

# JSON schemas for OpenRouter structured output, shared by the release tooling
# scripts. Each method returns the `json_schema` payload for a
# `response_format: { type: "json_schema" }` request.
module StructuredOutputService
  class << self
    def release_notes
      {
        name: "release_notes",
        strict: true,
        schema: {
          type: "object",
          properties: {
            docs_markdown: {type: "string"},
            slack_highlights: {type: "string"},
            slack_details: {
              type: "array",
              items: {type: "string"}
            },
            warning: {type: %w[string null]},
            migration_commands: {
              type: %w[array null],
              items: {type: "string"}
            }
          },
          required: %w[docs_markdown slack_highlights slack_details warning migration_commands],
          additionalProperties: false
        }
      }
    end

    def migration_guide
      {
        name: "migration_guide",
        strict: true,
        schema: {
          type: "object",
          properties: {
            required: {type: "boolean"},
            manual_intervention: {type: "boolean"},
            manual_intervention_reason: {type: %w[string null]},
            summary: {type: "string"},
            guide_markdown: {type: %w[string null]}
          },
          required: %w[required manual_intervention manual_intervention_reason summary guide_markdown],
          additionalProperties: false
        }
      }
    end
  end
end
