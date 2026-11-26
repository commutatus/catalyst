module Catalyst
  module Mcp
    # Names the Scout transaction for each MCP request after its OpenTelemetry MCP span name,
    # e.g. "MCP/tools/call user_list" or "MCP/tools/list":
    # https://opentelemetry.io/docs/specs/semconv/gen-ai/mcp/
    class Instrumentation
      SCOUT_TRANSACTION_PREFIX = "MCP/".freeze

      class << self
        # Hooked into the mcp gem via MCP::Configuration#around_request. `data` is the gem's
        # instrumentation hash; it gains :tool_name, :prompt_name, etc. while the request runs.
        def around_request(data, &request_handler)
          request_handler.call
        ensure
          rename_scout_transaction(span_name(data))
        end

        # "<mcp.method.name> <target>", or just the method when there is no tool or prompt.
        def span_name(data)
          [data[:method], data[:tool_name] || data[:prompt_name]].compact.join(" ")
        end

        def rename_scout_transaction(name)
          return unless defined?(::ScoutApm::Transaction)

          ::ScoutApm::Transaction.rename("#{SCOUT_TRANSACTION_PREFIX}#{name}")
        end
      end
    end
  end
end
