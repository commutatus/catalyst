class CtBotMcp < RubyLLM::MCP
  class Transport
    def initialize
      @server = CmAdmin::Mcp::Server.build
    end

    def request(message, **)
      JSON.parse(@server.handle_json(message.to_json))
    end

    def notify(message, **)
      @server.handle_json(message.to_json)
      nil
    end
    alias_method :cancel, :notify

    def close
    end
  end

  transport { Transport.new }
  requires_approval if: ->(tool) { !tool.read_only? }
end
