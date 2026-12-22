class Catalyst::BotMcp < RubyLLM::MCP
  UPFRONT_TOOL_NAMES = Catalyst::Mcp::Server::GLOBAL_TOOLS.map(&:tool_name).freeze

  class Transport
    def request(message, **)
      JSON.parse(server.handle_json(message.to_json))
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
