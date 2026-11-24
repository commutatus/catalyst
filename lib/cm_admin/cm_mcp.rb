# frozen_string_literal: true

require "mcp"

module CmAdmin
  module Mcp
    AUDIT_MARKER = "-via-mcp"
  end
end

loader = Zeitwerk::Loader.new
mcp_dir = File.expand_path("mcp", __dir__)
loader.push_dir(mcp_dir, namespace: CmAdmin::Mcp)
loader.setup
