class AskUserQuestionTool < RubyLLM::Tool
  description <<~TEXT.squish
    Ask the user a clarifying question when the request is ambiguous or a choice is needed before you can continue.
    Provide 2-4 short options when there are clear choices; the user can always reply with their own answer instead.
    Ask one question at a time and do not repeat the question in your text response.
  TEXT

  parameters do
    string :question, description: "The question to ask the user"
    array :options, description: "Suggested answers the user can pick from", required: false do
      object do
        string :label, description: "Short answer text (1-5 words)"
        string :description, description: "What choosing this option means", required: false
      end
    end
    boolean :multi_select, description: "Allow the user to pick more than one option", required: false
  end

  requires_approval { nil }

  def execute(**) = nil
end
