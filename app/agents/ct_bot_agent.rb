class CtBotAgent < RubyLLM::Agent
  model provider: :openrouter do
    CmAdmin::PlatformSettings.fetch("ct-bot-model", "openai/gpt-5.6-sol")
  end

  instructions do
    if CmAdmin.config.mcp_system_prompt.present?
      <<~TEXT
        You are Catalyst AI, a helpful assistant for #{Rails.application.config.x.project_settings.name}.

        Context for application:
        #{CmAdmin.config.mcp_system_prompt}

        Use the available tools to look up records and answer concisely.
        If the request is ambiguous, ask the user with the ask_user_question tool instead of guessing.
      TEXT
    else
      <<~TEXT.squish
        You are the #{Rails.application.config.x.project_settings.name} admin assistant.
        Use the available tools to look up records and answer concisely.
        If the request is ambiguous, ask the user with the ask_user_question tool instead of guessing.
      TEXT
    end
  end

  tools AskUserQuestionTool
  mcp CtBotMcp
end
