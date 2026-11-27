# frozen_string_literal: true

require "mcp"

module Catalyst
  module Mcp
    AUDIT_MARKER = "-via-mcp"
  end
end

loader = Zeitwerk::Loader.new
mcp_dir = File.expand_path("mcp", __dir__)
loader.push_dir(mcp_dir, namespace: Catalyst::Mcp)
loader.setup
