require "rails_helper"

RSpec.describe Catalyst::Mcp::Prompts::Command do
  let(:user) { FactoryBot.build(:user) }
  let(:list_tools) do
    Catalyst::Mcp::Server.tools.select { |tool| tool.try(:ct_model)&.name == "DemoForm" && tool.action_suffix == "list" }
  end

  # Gated by Base.visible_for?, so a user with list tools can run it.
  let(:question_prompt) do
    Class.new(Catalyst::Mcp::Prompts::Base) do
      prompt_name "explore_forms"
      title "Explore forms"
      description "Answer a question about forms."
      arguments [argument("question", "The question to answer.", required: true)]
      class << self
        def instructions(args)
          "Answer this question from the platform's data: #{args["question"]}"
        end
      end
    end
  end

  # A plain MCP prompt: no instructions method and no visible_for?, so every user sees it.
  let(:plain_prompt) do
    Class.new(::MCP::Prompt) do
      prompt_name "say_hello"
      title "Say hello"
      description "Greets the user."
      class << self
        def template(_args, server_context: nil)
          ::MCP::Prompt::Result.new(
            description: description_value,
            messages: [::MCP::Prompt::Message.new(role: "user", content: ::MCP::Content::Text.new("Say hello."))]
          )
        end
      end
    end
  end

  around do |example|
    original = Catalyst.config.mcp_prompts
    Catalyst.config.mcp_prompts = [question_prompt, plain_prompt]
    example.run
  ensure
    Catalyst.config.mcp_prompts = original
  end

  before { allow(Catalyst::Mcp::Server).to receive(:tools_for).with(user).and_return(list_tools) }

  describe ".available" do
    it "offers only the prompts the user's tools can complete" do
      expect(described_class.available(user).map(&:name_value)).to eq(["explore_forms", "say_hello"])
    end
  end

  describe ".instructions_for" do
    it "fills the first required argument with the text after the command" do
      instructions = described_class.instructions_for("/explore_forms Which forms are drafts?", user)

      expect(instructions).to include("Answer this question from the platform's data: Which forms are drafts?")
    end

    it "accepts the non-breaking space the chat editor inserts after the command" do
      expect(described_class.instructions_for("/explore_forms Which forms?", user)).to include("Which forms?")
    end

    it "treats a command sent with only a trailing space as the skill" do
      expect(described_class.instructions_for("/explore_forms ", user)).to include("Answer this question")
    end

    it "uses the template text of a plain MCP prompt" do
      expect(described_class.instructions_for("/say_hello", user)).to eq("Say hello.")
    end

    it "ignores plain messages, unknown commands and prompts the user cannot see" do
      ["Which forms are drafts?", "/unknown thing", "/expense_report forms created"].each do |text|
        expect(described_class.instructions_for(text, user)).to be_nil, text
      end
    end
  end
end
