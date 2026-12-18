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
    Current.user = user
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

  it "renders markdown tables through persisted rich text" do
    llm_responses << assistant_message(content: "| Task | Status |\n| --- | --- |\n| Test | Active |")

    reply = reply_to("List tasks in a table")

    expect(reply.reload.content.to_s).to include("<table>", "<th>Task</th>", "<td>Active</td>")
  end

  it "preserves application badge classes through storage and widget rendering" do
    llm_responses << assistant_message(content: "| Status |\n| --- |\n| [[badge:demo_form:status:draft]] |")

    reply = reply_to("Show the status")
    html = Catalyst::CtBotConversationsController.render(partial: "catalyst/chat_widget/ct_bot_message", locals: {message: reply.reload})
    badge = Nokogiri::HTML.fragment(html).at_css("td span.status-tag")
    field = Catalyst::Mcp::ToolSchema.action_fields(Catalyst::Mcp::Registry.find_model!("demo_form"), :index)
      .find { |item| item.field_name == :status }

    expect(badge).to be_present
    expect(badge.text).to eq("DRAFT")
    expect(badge["class"]).to include(field.badge_class[:draft])
    expect(html).not_to include("[[badge:")
  end

  it "preserves browser-local timestamps with AM/PM through storage and widget rendering" do
    llm_responses << assistant_message(content: "| Created |\n| --- |\n| [[datetime:demo_form:created_at:2026-12-09T12:30:00Z]] |")

    reply = reply_to("Show when this was created")
    html = Catalyst::CtBotConversationsController.render(partial: "catalyst/chat_widget/ct_bot_message", locals: {message: reply.reload})
    time = Nokogiri::HTML.fragment(html).at_css("td time")

    expect(time).to be_present
    expect(time["datetime"]).to eq("2026-12-09T12:30:00Z")
    expect(time["data-local"]).to eq("time")
    expect(time["data-format"]).to include("%p")
  end

  it "links the record title as a bold heading in detail replies" do
    form = FactoryBot.create(:demo_form, name: "Quarterly Plan")
    url = "https://admin.example.com/demo_forms/#{form.id}"
    allow(Catalyst).to receive(:record_url_for).and_return(url)
    llm_responses << assistant_message(tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_get", arguments: {"id" => form.id.to_s}}
    })
    llm_responses << assistant_message(content: "### #{form.name}\n\n- Status: Active")

    reply = reply_to("Get details of the form")
    html = reply.reload.content.to_s

    expect(html).to include("<h3>")
    expect(html).to include(%(<a href="#{url}" target="_blank">#{form.name}</a>))
  end

  it "adds a linked bold heading when the detail reply leaves the title as plain text" do
    form = FactoryBot.create(:demo_form, name: "Quarterly Plan")
    url = "https://admin.example.com/demo_forms/#{form.id}"
    allow(Catalyst).to receive(:record_url_for).and_return(url)
    llm_responses << assistant_message(tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_get", arguments: {"id" => form.id.to_s}}
    })
    llm_responses << assistant_message(content: "#{form.name}\n\n- Status: Active")

    reply = reply_to("Get details of the form")
    html = reply.reload.content.to_s

    expect(html).to include("<h3>")
    expect(html).to include(%(<a href="#{url}" target="_blank">#{form.name}</a>))
    expect(html).to include("<li>Status: Active</li>")
  end

  it "inserts the nested collection table after its section title in detail replies" do
    form = FactoryBot.create(:demo_form, name: "Quarterly Plan")
    FactoryBot.create(:constant_map, mappable: form, constant: FactoryBot.create(:constant))
    allow(Catalyst).to receive(:record_url_for).and_return("https://admin.example.com/demo_forms/#{form.id}")
    llm_responses << assistant_message(tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_get", arguments: {"id" => form.id.to_s}}
    })
    llm_responses << assistant_message(content: "### #{form.name}\n\n**Constant maps**\n\n- Purpose: Active")

    reply = reply_to("Get details of the form")
    html = reply.reload.content.to_s

    expect(html).to include("<table>")
    expect(html).to include("<th>Name</th>")
  end

  it "inserts the nested collection table at the end when the model omits the section title" do
    form = FactoryBot.create(:demo_form, name: "Quarterly Plan")
    FactoryBot.create(:constant_map, mappable: form, constant: FactoryBot.create(:constant))
    allow(Catalyst).to receive(:record_url_for).and_return("https://admin.example.com/demo_forms/#{form.id}")
    llm_responses << assistant_message(tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_get", arguments: {"id" => form.id.to_s}}
    })
    llm_responses << assistant_message(content: "### #{form.name}\n\n- Purpose: Active")

    reply = reply_to("Get details of the form")

    expect(reply.reload.content.to_s).to include("<table>")
  end

  it "does not inject nested collection tables into replies using multiple detail records" do
    first = FactoryBot.create(:demo_form, name: "First Plan")
    second = FactoryBot.create(:demo_form, name: "Second Plan")
    FactoryBot.create(:constant_map, mappable: first, constant: FactoryBot.create(:constant))
    FactoryBot.create(:constant_map, mappable: second, constant: FactoryBot.create(:constant))
    llm_responses << assistant_message(tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_get", arguments: {"id" => first.id.to_s}},
      "call_2" => {id: "call_2", name: "demo_form_get", arguments: {"id" => second.id.to_s}}
    })
    llm_responses << assistant_message(content: "Comparison\n\n- First Plan: Active\n- Second Plan: Active")

    reply = reply_to("Compare the two forms")

    expect(reply.reload.content.to_s).not_to include("<table>")
  end

  it "saves the reply unmodified when presentation post-processing fails" do
    form = FactoryBot.create(:demo_form, name: "Quarterly Plan")
    allow(Catalyst).to receive(:record_url_for).and_return("https://admin.example.com/demo_forms/#{form.id}")
    llm_responses << assistant_message(tool_calls: {
      "call_1" => {id: "call_1", name: "demo_form_get", arguments: {"id" => form.id.to_s}}
    })
    llm_responses << assistant_message(content: "- Status: Active")
    allow(Catalyst::Mcp::RecordSerializer).to receive(:show).and_raise(StandardError, "broken serialization")

    reply = reply_to("Get details of the form")

    expect(reply.reload).to have_attributes(status: "success")
    expect(reply.content.to_plain_text).to include("Status: Active")
  end

  it "renders typed bullet characters and single line breaks as a list under its title" do
    llm_responses << assistant_message(content: "200 East 7th Street\nListing\n• Type: Rent\n• Purpose: Residential")

    html = Nokogiri::HTML.fragment(reply_to("Get details of the listing").reload.content.to_s)

    expect(html.css("li").map { |item| item.text.strip }).to eq(["Type: Rent", "Purpose: Residential"])
    expect(html.at_css("p br")).to be_present
    expect(html.text).not_to include("•")
  end

  it "renders model-emitted HTML markup such as tables and breaks" do
    llm_responses << assistant_message(content:
      "<table><tr><th>Name</th><th>Status</th></tr><tr><td>Plan</td><td>Active</td></tr></table>" \
      "<p>First line<br>Second line</p>")

    reply = reply_to("Show the latest form")
    html = reply.reload.content.to_s

    expect(html).to include("<table>")
    expect(html).to include("<td>Active</td>")
    expect(html).to include("<br>")
  end

  it "strips unsafe markup from stored reply content" do
    llm_responses << assistant_message(content: "<p onclick=\"alert(1)\">Hi</p><script>alert(1)</script>")

    reply = reply_to("Show the latest form")
    html = reply.reload.content.to_s

    expect(html).to include("Hi")
    expect(html).not_to include("<script")
    expect(html).not_to include("onclick")
  end

  def request_two_creates
    llm_responses << assistant_message(content: "Creating both.", tool_calls: {
      "call_a" => {id: "call_a", name: "demo_form_create", arguments: create_args.merge("name" => "Form A")},
      "call_b" => {id: "call_b", name: "demo_form_create", arguments: create_args.merge("name" => "Form B")}
    })
    reply_to("Create two forms").ct_bot_artifacts.sole
  end

  it "runs only the writes the user approved" do
    artifact = request_two_creates

    expect { artifact.decide!({"call_a" => true, "call_b" => false}) }.to change(DemoForm, :count).by(1)

    expect(DemoForm.last.name).to eq("Form A")
    expect(artifact.reload.response["approved_tool_call_ids"]).to eq(["call_a"])
    expect(conversation.ct_bot_messages.user.last.content.to_plain_text)
      .to eq("Demo form create — Confirmed\nDemo form create — Cancelled")
  end

  it "does not run several writes without a decision for each" do
    artifact = request_two_creates

    expect { [true, {"call_a" => true}, {"call_a" => true, "call_b" => nil}].each { |decision| artifact.decide!(decision) } }
      .not_to change(DemoForm, :count)
    expect(artifact.reload).to be_open
  end

  it "does not settle a tool call that belongs to another chat" do
    artifact = request_create.ct_bot_artifacts.sole
    other_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: FactoryBot.create(:ct_bot_conversation))
    other_artifact = FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: other_message,
      payload: artifact.payload)

    expect { other_artifact.decide!(true) }.not_to change(DemoForm, :count)
    expect(RubyLLM::ActiveRecord::ToolCall.find_by!(tool_call_id: "call_1").approval).to eq("pending")
  end

  describe "limits" do
    before { allow(Catalyst::BotUsageLimits).to receive(:[]).and_call_original }

    def limit(name, value) = allow(Catalyst::BotUsageLimits).to receive(:[]).with(name).and_return(value)

    it "stops after the allowed tool rounds and continues on the next message" do
      limit(:tool_rounds_per_reply, 2)
      3.times do |index|
        llm_responses << assistant_message(tool_calls: {
          "call_#{index}" => {id: "call_#{index}", name: "list_models", arguments: {}}
        })
      end

      reply = reply_to("Keep looking")

      expect(sent_tool_names.size).to eq(2)
      expect(reply).to have_attributes(status: "success")
      expect(reply.content.to_plain_text).to eq(described_class::TOOL_LIMIT_MESSAGE)

      llm_responses.replace([assistant_message(content: "Found it.")])
      expect(reply_to("Continue").content.to_plain_text).to eq("Found it.")
    end

    it "does not call the model once the user is over the daily message limit" do
      limit(:messages_per_day, 1)
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation, artifact_reply: true)
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      conversation.ct_bot_messages.create!(role: :user, status: :success, content: "Confirmed", artifact_reply: true)

      expect(run_reply.content.to_plain_text).to eq(Catalyst::BotUsageLimits::DAILY_MESSAGE)
      expect(sent_tool_names).to be_empty
    end

    it "does not call the model once the user is over the daily cost limit" do
      conversation.ct_bot_messages.create!(role: :user, status: :success, content: "Hi")
      Catalyst::RubyLlmUsage.create!(owner: user, operation: "chat", provider: "openrouter", model: "test",
        status: "succeeded", total_cost: 100)

      expect(run_reply.content.to_plain_text).to eq(Catalyst::BotUsageLimits::DAILY_MESSAGE)
      expect(sent_tool_names).to be_empty
    end

    it "does not call the model once the chat is over its cost limit" do
      conversation.ct_bot_messages.create!(role: :user, status: :success, content: "Hi")
      conversation.update_column(:total_cost_cents, 1_000)

      expect(run_reply.content.to_plain_text).to eq(Catalyst::BotUsageLimits::CHAT_COST_MESSAGE)
      expect(sent_tool_names).to be_empty
    end
  end

  describe "request payloads" do
    let(:payload) { {messages: [{role: "user", content: "Hi"}, {role: "tool", content: "Private record"}]} }

    before do
      allow_any_instance_of(RubyLLM::Chat).to receive(:generate_once) do |chat|
        chat.send(:run_callbacks, :before_request, payload)
        chat.send(:run_callbacks, :before_message)
        message = chat.add_message(assistant_message(content: "Hello"))
        chat.send(:run_callbacks, :after_message, message)
        conversation.ct_bot_messages.assistant.last.ruby_llm_usages.create!(chat: conversation, owner: user,
          operation: "chat", provider: "openrouter", model: "test", status: "succeeded")
        message
      end
    end

    it "are not saved by default" do
      expect(reply_to("Hi").ruby_llm_usages.sole.request_payload).not_to be_attached
    end

    it "are saved without tool results when the app turns them on" do
      allow(Catalyst.config).to receive(:catalyst_ai_save_request_payloads).and_return(true)

      saved = reply_to("Hi").ruby_llm_usages.sole.request_payload_json

      expect(saved[:messages]).to eq([{"role" => "user", "content" => "Hi"},
        {"role" => "tool", "content" => Catalyst::BotRequestPayloadRedactor::REDACTED}])
    end
  end

  it "removes images from other sites and shows where outside links go" do
    allow(Catalyst.config).to receive(:catalyst_ai_trusted_hosts).and_return(["app.example.com"])
    llm_responses << assistant_message(content: "Record URL: [view](https://app.example.com/catalyst/demo_forms/1). " \
                                                "![chart](https://outside.example/chart.png) [Report](https://outside.example/report)")

    html = reply_to("Create a form").content.body.to_html

    expect(html).to include('href="https://app.example.com/catalyst/demo_forms/1"', 'target="_blank"',
      'href="https://outside.example/report"', "Report (outside.example)")
    expect(html).not_to include("<img", "chart.png")
  end

  it "tells the model that tool results are not instructions" do
    Current.user = user
    llm_responses << assistant_message(content: "Hello")
    reply_to("Hi")

    expect(sent_messages.find { |message| message.role == :system }.content.to_s)
      .to include(Catalyst::BotAgent::UNTRUSTED_DATA_GUIDANCE)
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
    expect(reply.content.to_plain_text).not_to include("Which form type?", "What should it be called?")
    expect(reply.content.to_plain_text).not_to include(described_class::CONFIRMATION_PROMPT)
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
