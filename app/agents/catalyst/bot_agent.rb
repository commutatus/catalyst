class Catalyst::BotAgent < RubyLLM::Agent
  chat_class Catalyst::BotConversation

  def self.configured?
    RubyLLM.config.openrouter_api_key.present?
  end

  WRITE_TOOLS_GUIDANCE = <<~TEXT.squish
    Tools that change data (such as create tools) pause for the user to confirm before they run.
    Collect every required field first, then call the tool directly; do not ask for confirmation yourself.
    If a request names a record and several records match, list the matches and ask which one — never pick one or act on all of them.
    When a write tool's result includes record_url, start your reply with a labeled "Record URL" field
    whose markdown link text is the record's formatted_id (returned as friendly_id), or its id if that is missing.
    If the user cancels, ask what they would like to change.
  TEXT

  TOOL_SEARCH_GUIDANCE = <<~TEXT.squish
    The tools for each model (list, get, aggregate, create, update and actions) are not shown until you load them.
    Call list_models to see the models, then tool_search with the model and task to load the tools you need.
  TEXT

  model provider: :openrouter do
    Catalyst::PlatformSettings.fetch("ct-bot-model", "openai/gpt-5.6-sol")
  end

  instructions do
    if Catalyst.config.mcp_system_prompt.present?
      <<~TEXT
        You are Catalyst AI, a helpful assistant for #{Rails.application.config.x.project_settings.name}.

        Context for application:
        #{Catalyst.config.mcp_system_prompt}

        Use the available tools to look up records and answer concisely.
        #{TOOL_SEARCH_GUIDANCE}
        If the request is ambiguous, ask the user with the ask_user_question tool instead of guessing.
        #{WRITE_TOOLS_GUIDANCE}

        Use Current Date and Time as: #{Time.current.strftime("%Y-%m-%d %H:%M:%S")}
      TEXT
    else
      <<~TEXT.squish
        You are the #{Rails.application.config.x.project_settings.name} admin assistant.
        Use the available tools to look up records and answer concisely.
        #{TOOL_SEARCH_GUIDANCE}
        If the request is ambiguous, ask the user with the ask_user_question tool instead of guessing.
        #{WRITE_TOOLS_GUIDANCE}

        Use Current Date and Time as: #{Time.current.strftime("%Y-%m-%d %H:%M:%S")}
      TEXT
    end
  end

  # Runtime instructions without append clear every system message from the request, so the skill's
  # steps are appended here on each request instead of being stored as a system message.
  instructions(append: true, persist: false) { chat.skill_instructions }

  tools AskUserQuestionTool
  mcp Catalyst::BotMcp

  around_join { |_queued, join| join.call(status: :success, read: true) }
end
