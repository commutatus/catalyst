class AskUserQuestionTool < RubyLLM::Tool
  description <<~TEXT.squish
    Ask the user clarifying questions when the request is ambiguous or choices are needed before you can continue.
    Put every question you need answered right now into one call (1-4 questions); the user answers them together.
    Use single_select or multi_select with 2-4 short options when there are clear choices; the user can always type their own answer instead.
    Use text for open-ended answers such as names, dates or descriptions.
    Do not repeat the questions in your text response.
  TEXT

  parameters do
    array :questions, description: "The questions to ask, in the order the user should answer them" do
      object do
        string :question, description: "The question to ask the user"
        string :type, enum: Catalyst::BotArtifact::QUESTION_TYPES.keys,
          description: "How the user answers: #{Catalyst::BotArtifact::QUESTION_TYPES.map { |type, help| "#{type} (#{help})" }.join(", ")}"
        boolean :is_required,
          description: "Whether the user must answer this question before submitting (true) or may skip it (false)"
        array :options, description: "Suggested answers for single_select and multi_select; omit for text", required: false do
          object do
            string :label, description: "Short answer text (1-5 words)"
            string :description, description: "What choosing this option means", required: false
          end
        end
      end
    end
  end

  requires_approval { nil }

  def execute(**) = nil
end
