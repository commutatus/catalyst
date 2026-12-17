module Catalyst
  module Mcp
    module Prompts
      # Base class for MCP prompts. Host apps define their own prompts by subclassing this and
      # dropping the file in app/mcp/prompts/ (or registering the class via
      # Catalyst.config.mcp_prompts); the server picks them up automatically. A prompt only
      # returns instructions for the conversation; every tool it mentions still runs through
      # the user's permissions when called.
      class Base < ::MCP::Prompt
        class << self
          # Whether a user who can see +tools+ can complete this prompt. Hidden otherwise.
          def visible_for?(tools)
            tools.any? { |tool| tool.try(:action_suffix).to_s.in?(%w[list search aggregate]) }
          end

          def template(args, server_context: nil)
            args = (args || {}).to_h.transform_keys(&:to_s)
            ::MCP::Prompt::Result.new(
              description: description_value,
              messages: [::MCP::Prompt::Message.new(role: "user", content: ::MCP::Content::Text.new(instructions(args)))]
            )
          end

          def instructions(_args)
            raise NotImplementedError
          end

          private

          def argument(name, description, required: false)
            ::MCP::Prompt::Argument.new(name:, description:, required:)
          end

          def scope_line(args)
            model = args["model"].presence
            model ? "Work with the `#{model}` model (its tools start with `#{model}_`)." : "Call `list_models` first to pick the right model."
          end
        end
      end
    end
  end
end
