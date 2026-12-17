require "rails_helper"

RSpec.describe "MCP prompts" do
  let(:server_class) { Catalyst::Mcp::Server }
  let(:demo_form_tools) { server_class.tools.select { |tool| tool.try(:ct_model)&.name == "DemoForm" } }

  # Registered via config; ExpenseReportPrompt is picked up by discovery instead.
  let(:list_prompt) do
    Class.new(Catalyst::Mcp::Prompts::Base) do
      prompt_name "form_summary"
      title "Form summary"
      description "Summarize form records."
      class << self
        def instructions(args)
          "Summarize: #{args["question"]}\n#{scope_line(args)}"
        end
      end
    end
  end

  # A prompt without visible_for? is shown to every user.
  let(:always_prompt) do
    Class.new(::MCP::Prompt) do
      prompt_name "always_on"
      title "Always on"
      description "Shown to every user."
      class << self
        def template(args, server_context: nil)
          ::MCP::Prompt::Result.new(
            description: description_value,
            messages: [::MCP::Prompt::Message.new(role: "user", content: ::MCP::Content::Text.new("Say hello."))]
          )
        end
      end
    end
  end

  def tools_with_suffixes(*suffixes)
    demo_form_tools.select { |tool| tool.action_suffix.in?(suffixes) }
  end

  def prompt_names(tools)
    server_class.prompts_for(tools).map(&:name_value)
  end

  around do |example|
    original = Catalyst.config.mcp_prompts
    Catalyst.config.mcp_prompts = [list_prompt, always_prompt]
    example.run
  ensure
    Catalyst.config.mcp_prompts = original
  end

  describe ".prompts_for" do
    it "lists every prompt when the user has the tools they need" do
      expect(prompt_names(demo_form_tools)).to include("form_summary", "always_on", "expense_report")
    end

    it "lists only the prompts the user can complete" do
      expect(prompt_names(tools_with_suffixes("list", "get"))).to eq(["form_summary", "always_on"])
    end

    it "lists the default-gated prompt when the user can only search records" do
      expect(prompt_names(tools_with_suffixes("search"))).to eq(["form_summary", "always_on"])
    end

    it "hides gated prompts from users without the tools" do
      expect(prompt_names(tools_with_suffixes("get"))).to eq(["always_on"])
    end

    it "shows ungated prompts even when only global tools are visible" do
      expect(prompt_names(Catalyst::Mcp::Server::GLOBAL_TOOLS)).to eq(["always_on"])
    end
  end

  describe "templates" do
    def prompt_text(prompt, args)
      prompt.template(args).to_h[:messages].first[:content][:text]
    end

    it "puts the question and the chosen model into a host prompt" do
      text = prompt_text(list_prompt, {question: "How many drafts?", model: "demo_form"})

      expect(text).to include("How many drafts?", "`demo_form_`")
    end

    it "tells the assistant to pick a model when none is given" do
      text = prompt_text(list_prompt, {question: "How many users?"})

      expect(text).to include("Call `list_models` first")
    end

    it "includes only the report details that were given" do
      text = prompt_text(Mcp::Prompts::ExpenseReportPrompt, {metric: "reimbursed", group_by: "status"})

      expect(text).to include("reimbursed", "Break down by: status")
      expect(text).not_to include("Period:")
    end
  end

  describe "over JSON-RPC" do
    let(:server) { server_class.build }

    before { allow(server_class).to receive(:tools_for).and_return(tools_with_suffixes("list", "get", "aggregate")) }

    it "lists only the prompts the user can complete" do
      response = server.handle({jsonrpc: "2.0", id: 1, method: "prompts/list"})

      expect(response[:result][:prompts].pluck(:name)).to include("form_summary", "always_on", "expense_report")
    end

    it "returns the prompt messages with the arguments filled in" do
      response = server.handle({jsonrpc: "2.0", id: 2, method: "prompts/get",
        params: {name: "expense_report", arguments: {metric: "reimbursed"}}})

      expect(response[:result][:messages].first[:content][:text]).to include("reimbursed")
    end

    it "rejects a call missing a required argument" do
      response = server.handle({jsonrpc: "2.0", id: 3, method: "prompts/get", params: {name: "expense_report", arguments: {}}})

      expect(response[:error]).to be_present
    end
  end
end
