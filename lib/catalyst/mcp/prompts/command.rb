module Catalyst
  module Mcp
    module Prompts
      # Slash commands for the chat widget: the app's MCP prompts, filtered to the ones the
      # signed-in user has the tools to complete, wrapped for the command menu.
      class Command
        COMMAND_PATTERN = /\A\/(?<name>[a-z_]+)(?:\s+(?<text>.+))?\z/m

        def self.available(user)
          Server.prompts_for(Server.tools_for(user)).map { |prompt| new(prompt) }
        end

        # "/expense_report total reimbursed amount" fills the prompt's first required argument with the
        # text after the command. Nil for plain messages, unknown commands and prompts the user cannot
        # see, so a plain message is never mistaken for a skill.
        def self.instructions_for(text, user)
          match = text.to_s.tr(" ", " ").strip.match(COMMAND_PATTERN)
          return unless match

          command = available(user).find { |candidate| candidate.name_value == match[:name] }
          command&.instructions_for(match[:text])
        end

        def initialize(prompt)
          @prompt = prompt
        end

        def name_value = @prompt.name_value

        def description_value = @prompt.description_value

        def instructions_for(text = nil)
          args = {}
          required = @prompt.arguments_value.find(&:required)
          args[required.name] = text if required && text.present?
          return @prompt.instructions(args) if @prompt.respond_to?(:instructions)

          # Host apps may register plain ::MCP::Prompt classes, which only have template.
          @prompt.template(args).messages.filter_map { |message| message.content.try(:text) }.join("\n\n")
        end
      end
    end
  end
end
