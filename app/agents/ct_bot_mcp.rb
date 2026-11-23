class CtBotMcp < RubyLLM::MCP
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

    def server = CmAdmin::Mcp::Server.build
  end

  transport { Transport.new }
  requires_approval if: ->(tool) { !tool.read_only? }
end
