class Catalyst::BotMcp < RubyLLM::MCP
  UPFRONT_TOOL_NAMES = Catalyst::Mcp::Server::GLOBAL_TOOLS.map(&:tool_name).freeze

  class Transport
    def request(message, **)
      response = JSON.parse(server.handle_json(message.to_json))
      request = message.deep_stringify_keys
      if request["method"] == "tools/call" && !response.dig("result", "isError")
        tool_name = request.dig("params", "name").to_s
        model = Catalyst::Mcp::Registry.mcp_models.sort_by { |item| -item.mcp_name.length }
          .find { |item| tool_name.start_with?("#{item.mcp_name}_") }
        if model
          Array(response.dig("result", "content")).each do |content|
            next unless content["type"] == "text"

            begin
              content["text"] = Catalyst::BotPresentation.tool_result(JSON.parse(content["text"]), model).to_json
            rescue JSON::ParserError
              next
            rescue => e
              Rails.logger.error("Catalyst::BotMcp presentation transformation failed: #{e.class} - #{e.message}")
            end
          end
        end
      end
      response
    end

    def notify(message, **)
      server.handle_json(message.to_json)
      nil
    end
    alias_method :cancel, :notify

    def close
    end

    private

    def server = Catalyst::Mcp::Server.build
  end

  transport { Transport.new }
  requires_approval if: ->(tool) { !tool.read_only? }

  def tools
    super.each { |tool| tool.defer unless UPFRONT_TOOL_NAMES.include?(tool.server_name) }
  end
end
