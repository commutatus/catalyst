# frozen_string_literal: true

require 'mcp'

require_relative 'mcp/authorization'
require_relative 'mcp/serializers/field_schema'
require_relative 'mcp/serializers/field_value'
require_relative 'mcp/serializers/show'
require_relative 'mcp/edit_serializer'
require_relative 'mcp/create_serializer'
require_relative 'mcp/model_resolver'
require_relative 'mcp/tools/global/list_models_tool'
require_relative 'mcp/tools/global/fetch_options_tool'
require_relative 'mcp/tool_factory'
require_relative 'mcp/middleware/auth'
require_relative 'mcp/server'
require_relative 'mcp/rack_app'
