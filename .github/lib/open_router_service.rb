# frozen_string_literal: true

require "httparty"
require "json"

require_relative "structured_output_service"

# Shared client for the OpenRouter chat completions API, used by the release
# tooling scripts (release notes, migration guide). Raises Error on every
# failure so each caller can choose to fall back or fail the job.
# Requires the httparty gem (installed by the workflow, not a gem dependency).
class OpenRouterService
  include HTTParty

  base_uri "https://openrouter.ai/api/v1"
  DEFAULT_MODEL = "openai/gpt-6-luna"
  MAX_OUTPUT_TOKENS = 80_000

  class Error < StandardError; end

  def self.model
    ENV.fetch("OPENROUTER_MODEL", nil).to_s.strip.then { |m| m.empty? ? DEFAULT_MODEL : m }
  end

  def initialize(title:, api_key: ENV.fetch("OPENROUTER_API_KEY", nil))
    raise Error, "OPENROUTER_API_KEY not set" if api_key.to_s.empty?

    @headers = {
      "Content-Type" => "application/json",
      "Authorization" => "Bearer #{api_key}",
      "HTTP-Referer" => "https://github.com/commutatus/cm-admin",
      "X-Title" => title
    }
  end

  # Sends a chat completion with a strict JSON schema and returns the parsed
  # response object. schema_name is a StructuredOutputService method name.
  def structured_chat(schema_name:, messages:, temperature: 0.2, max_tokens: MAX_OUTPUT_TOKENS, read_timeout: 300)
    response = self.class.post("/chat/completions",
      headers: @headers,
      body: JSON.generate({
        model: self.class.model,
        messages: messages,
        temperature: temperature,
        max_tokens: max_tokens,
        response_format: {
          type: "json_schema",
          json_schema: StructuredOutputService.public_send(schema_name)
        }
      }),
      open_timeout: 20,
      read_timeout: read_timeout)
    raise Error, "OpenRouter request failed: #{response.code} #{response.message}" unless response.success?

    data = response.parsed_response
    raise Error, "OpenRouter response truncated (max_tokens hit)" if data.dig("choices", 0, "finish_reason") == "length"
    content = data.dig("choices", 0, "message", "content")
    raise Error, "OpenRouter returned no content" unless content

    JSON.parse(content.to_s.gsub(/^```json\s*\n?/, "").gsub(/\n?```\s*$/, ""))
  rescue JSON::ParserError => e
    raise Error, "OpenRouter returned invalid JSON: #{e.message}"
  end
end
