module CmAdmin
  class McpController < ::ActionController::API
    wrap_parameters false

    def handle
      status, headers, body = CmAdmin::Mcp::RackApp.call(request.env)
      self.status = status
      response.headers.merge!(headers)
      self.response_body = body
    end
  end
end
