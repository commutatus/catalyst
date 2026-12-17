require "rails_helper"

RSpec.describe Catalyst::CtBotReplyService do
  let(:role) { Catalyst::Role.find_or_create_by(name: "CT Bot Create Role") }
  let(:user) { FactoryBot.create(:user, ct_role: role) }
  let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }
  let(:create_args) { {"name" => "Bot Form", "age" => 30, "user_id" => user.id} }
  let(:llm_responses) { [] }
  let(:sent_messages) { [] }
  let(:sent_tool_names) { [] }

  before do
    %w[index show new create].each do |action|
      Catalyst::Permission.find_or_create_by(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    %w[index show].each do |action|
      Catalyst::Permission.find_or_create_by(ct_role_id: role.id, ar_model_name: "User", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    @openrouter_api_key = RubyLLM.config.openrouter_api_key
    RubyLLM.config.openrouter_api_key = "test"
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
    allow_any_instance_of(RubyLLM::Chat).to receive(:generate_once) do |chat|
      sent_messages.replace(chat.messages.dup)
      sent_tool_names << chat.send(:request_tools).keys
      chat.send(:run_callbacks, :before_message)
      message = chat.add_message(llm_responses.shift)
      chat.send(:run_callbacks, :after_message, message)
      message
    end
  end

  after do
    RubyLLM.config.openrouter_api_key = @openrouter_api_key
    Current.reset
    Catalyst::Current.reset
  end

  def assistant_message(content: nil, tool_calls: nil)
    RubyLLM::Message.new(role: :assistant, content:, tool_calls:, finish_reason: tool_calls ? :tool_calls : :stop)
  end

  def reply_to(content)
    conversation.ct_bot_messages.create!(role: :user, status: :success, content:)
    run_reply
  end

  def run_reply
    described_class.call(conversation)
    conversation.ct_bot_messages.assistant.order(:created_at, :id).last
  end

  def request_create
    llm_responses << assistant_message(content: "Creating the form.", tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_create", arguments: create_args}
    })
    reply_to("Create a demo form called Bot Form")
  end

  it "defers model tools behind tool_search and keeps the global tools up front" do
    ::Current.user = user
    chat = Catalyst::BotAgent.find(conversation.id)

    expect(chat.deferred_tools.keys).to include(:demo_form_create, :user_list)
    expect(chat.deferred_tools.keys).not_to include(:list_models, :fetch_options, :current_user,
      :file_upload_request, AskUserQuestionTool.tool_name.to_sym)
    expect(chat.tools.keys).to include(:tool_search, :list_models, AskUserQuestionTool.tool_name.to_sym)
  end

  it "sends a model tool once tool_search loads it" do
    llm_responses << assistant_message(tool_calls: {
      "call_search" => {id: "call_search", name: "tool_search", arguments: {query: "select:demo_form_create"}}
    })
    llm_responses << assistant_message(content: "I can create demo forms.")

    reply = reply_to("Can you create demo forms?")

    expect(reply).to have_attributes(status: "success")
    expect(sent_tool_names.first).to include(:tool_search, :list_models)
    expect(sent_tool_names.first).not_to include(:demo_form_create)
    expect(sent_tool_names.last).to include(:demo_form_create)
    expect(sent_tool_names.last).not_to include(:user_list)
  end

  it "pauses create tool calls for confirmation without running them" do
    reply = nil
    expect { reply = request_create }.not_to change(DemoForm, :count)

    expect(reply).to have_attributes(status: "success")
    expect(reply.content.to_plain_text).to include(described_class::CONFIRMATION_PROMPT)
    artifact = reply.ct_bot_artifacts.sole
    expect(artifact).to be_confirmation
    expect(artifact).to be_open
    expect(artifact.tool_calls).to eq([{"id" => "call_1", "name" => "demo_form_create", "arguments" => create_args}])
  end

  it "runs the stored tool call once the user confirms" do
    artifact = request_create.ct_bot_artifacts.sole
    expect { artifact.decide!(true) }.to change(DemoForm, :count).by(1)
    llm_responses << assistant_message(content: "Created Bot Form.")

    reply = run_reply

    expect(reply).to have_attributes(status: "success")
    expect(reply.content.to_plain_text).to include("Created Bot Form.")
    expect(DemoForm.last).to have_attributes(name: "Bot Form", age: 30)
    tool_result = sent_messages.find { |message| message.role == :tool }
    expect(tool_result.tool_call_id).to eq("call_1")
  end

  it "renders reply links with target blank" do
    llm_responses << assistant_message(content: "Record Url: [view](https://example.com/catalyst/demo_forms/1).")

    reply = reply_to("Create a form")

    expect(reply.content.to_s).to include('href="https://example.com/catalyst/demo_forms/1"',
      'target="_blank"')
  end

  describe "record chips" do
    before do
      allow(Rails.application.credentials).to receive(:[]).and_call_original
      allow(Rails.application.credentials).to receive(:[]).with(:be_url).and_return("https://example.com")
    end

    it "shows a record link the assistant names as a chip inside the sentence, once" do
      llm_responses << assistant_message(content: "Found [Ada](https://example.com/catalyst/users/1) and [Other](/catalyst/users/2).")

      reply = reply_to("Who did you find?")

      expect(reply.content.to_s).to include('href="/catalyst/users/1"', 'href="/catalyst/users/2"')
      expect(reply.content.to_s.scan("chat-widget__record-chip").size).to eq(2)
      expect(reply.ct_bot_artifacts).to be_empty
    end

    it "leaves links that are not record URLs as plain links" do
      llm_responses << assistant_message(content: "See [help](https://example.com/docs).")

      reply = reply_to("Help")

      expect(reply.content.to_s).to include('href="https://example.com/docs"')
      expect(reply.content.to_s).not_to include("chat-widget__record-chip")
    end

    it "does not chip record-shaped links to another host or scheme" do
      content = "[a](https://evil.test/catalyst/users/1) [b](javascript:alert(1)//catalyst/users/1) " \
        "[c](https://example.com/x/catalyst/users/1)"
      llm_responses << assistant_message(content:)

      expect(reply_to("Who?").content.to_s).not_to include("chat-widget__record-chip")
    end
  end

  describe "skill commands" do
    let(:skill_steps) { "Answer this question from the platform's data: Which forms are drafts?" }
    let(:explore_prompt) do
      Class.new(Catalyst::Mcp::Prompts::Base) do
        prompt_name "explore_data"
        title "Explore data"
        description "Answer a question from the platform's data."
        arguments [argument("question", "The question to answer.", required: true)]
        class << self
          def instructions(args)
            "Answer this question from the platform's data: #{args["question"]}"
          end
        end
      end
    end

    around do |example|
      original = Catalyst.config.mcp_prompts
      Catalyst.config.mcp_prompts = [explore_prompt]
      example.run
    ensure
      Catalyst.config.mcp_prompts = original
    end

    def system_texts = sent_messages.select { |message| message.role == :system }.map { |message| message.content.to_s }

    it "sends the skill's steps to the model with the agent's instructions" do
      llm_responses << assistant_message(content: "Two drafts.")

      reply_to("/explore_data Which forms are drafts?")

      expect(system_texts.size).to eq(2)
      expect(system_texts.last).to include(skill_steps)
    end

    it "drops the steps once the user moves on to a plain message" do
      llm_responses << assistant_message(content: "Two drafts.") << assistant_message(content: "Hello!")
      reply_to("/explore_data Which forms are drafts?")

      reply_to("Thanks")

      expect(system_texts.join).not_to include(skill_steps)
    end
  end

  it "denies the stored tool call when the user cancels" do
    artifact = request_create.ct_bot_artifacts.sole
    artifact.decide!(false)
    llm_responses << assistant_message(content: "Okay, nothing was created.")

    reply = nil
    expect { reply = run_reply }.not_to change(DemoForm, :count)

    expect(reply.content.to_plain_text).to include("nothing was created")
    tool_result = sent_messages.find { |message| message.role == :tool }
    expect(tool_result.content.to_s).to include("denied")
  end

  it "saves every question of one ask_user_question call as a single question artifact" do
    questions = [
      {"question" => "Which form type?", "type" => "single_select", "options" => [{"label" => "Leave"}, {"label" => "Expense"}]},
      {"question" => "What should it be called?", "type" => "text"}
    ]
    llm_responses << assistant_message(tool_calls: {
      "call_q" => {id: "call_q", name: AskUserQuestionTool.tool_name, arguments: {questions:}}
    })

    reply = reply_to("Create a form")

    expect(reply).to have_attributes(status: "success")
    expect(reply.content.to_plain_text).to include("Which form type?", "What should it be called?")
    artifact = reply.ct_bot_artifacts.sole
    expect(artifact).to be_question
    expect(artifact.tool_call_id).to eq("call_q")
    expect(artifact.questions.map { |question| question.except("id") }).to eq(questions)
    expect(artifact.questions.pluck("id")).to all(be_present)
  end

  it "declines the pending tool call when the user replies with a new message instead" do
    request_create
    llm_responses << assistant_message(content: "Sure, what should I change?")

    reply = nil
    expect { reply = reply_to("Actually, change the age") }.not_to change(DemoForm, :count)

    tool_call = RubyLLM::ActiveRecord::ToolCall.find_by!(tool_call_id: "call_1")
    expect(tool_call.approval).to eq("denied")
    expect(reply.content.to_plain_text).to include("what should I change")
  end

  it "posts a new failed message without touching earlier messages when the run fails" do
    greeting = conversation.ct_bot_messages.create!(role: :assistant, status: :success,
      content: Catalyst::BotConversation.greeting)
    conversation.ct_bot_messages.create!(role: :user, status: :success, content: "hello")
    allow_any_instance_of(RubyLLM::Chat).to receive(:generate_once).and_raise(RubyLLM::Error, "boom")

    described_class.call(conversation)

    expect(greeting.reload).to have_attributes(status: "success")
    expect(greeting.content.to_plain_text).to eq(Catalyst::BotConversation.greeting)
    reply = conversation.ct_bot_messages.assistant.order(:id).last
    expect(reply).not_to eq(greeting)
    expect(reply).to have_attributes(status: "failed", read: false)
    expect(reply.content.to_plain_text).to include("something went wrong")
  end
end
