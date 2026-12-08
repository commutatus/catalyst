class Catalyst::BotArtifact < ApplicationRecord
  self.table_name = "ct_bot_artifacts"

  QUESTION_TYPES = {
    "single_select" => "the user picks one option or types a different answer in the Other box",
    "multi_select" => "the user picks any number of options and can add their own answer in the Other box",
    "text" => "the user types a free-text answer in a text box; options are not shown"
  }.freeze

  enum :kind, {question: 0, confirmation: 1}, validate: true

  belongs_to :ct_bot_message, inverse_of: :ct_bot_artifacts, class_name: "Catalyst::BotMessage"

  store_accessor :payload, :questions, :tool_calls

  validate :questions_valid, if: :question?
  validate :tool_calls_present, if: :confirmation?

  before_create :assign_question_ids, if: :question?

  def to_partial_path
    "catalyst/chat_widget/artifacts/#{kind}"
  end

  def open?
    closed_at.nil?
  end

  def approved?
    confirmation? && response&.dig("approved") == true
  end

  def answer!(answers)
    answers = questions.each_with_index.map { |question, index| clean_answer(question, answers[index]) }
    return false if answers.each_with_index.any? { |answer, index| rejected?(questions[index], answer) }

    close_with_reply!({answers: answers.compact}, answer_summary(answers))
  end

  def decide!(approved)
    return false unless confirmation?

    close_with_reply!({approved:}, approved ? "Confirmed" : "Cancelled")
  end

  private

  def clean_answer(question, answer)
    labels = (question["type"] == "text") ? [] : Array(answer&.dig(:selected)).compact_blank.uniq
    text = answer&.dig(:text).to_s.strip.presence
    picked = [*labels, text].compact
    unknown_labels = labels - Array(question["options"]).pluck("label")

    return if picked.empty?
    return false if unknown_labels.any?
    return false if picked.many? && question["type"] != "multi_select"

    {question_id: question["id"], selected: labels, text:}.compact_blank
  end

  def required?(question) = question["is_required"] != false

  def rejected?(question, answer) = answer == false || (answer.nil? && required?(question))

  def answer_summary(answers)
    answers_by_id = answers.compact.index_by { |answer| answer[:question_id] }
    questions.map do |question|
      answer = answers_by_id[question["id"]]
      text = answer ? [*answer[:selected], answer[:text]].compact.join(", ") : "Skipped"
      questions.one? ? text : "#{question["question"]} — #{text}"
    end.join("\n")
  end

  def close_with_reply!(response, content)
    with_lock do
      next false unless open?

      update!(response:, closed_at: Time.current)
      settle_tool_calls
      ct_bot_message.ct_bot_conversation.ct_bot_messages
        .create!(role: :user, status: :success, content: ERB::Util.html_escape(content).gsub("\n", "<br>"))
      true
    end
  end

  def settle_tool_calls
    call_ids = confirmation? ? tool_calls.pluck("id") : [tool_call_id]
    pending = RubyLLM::ActiveRecord::ToolCall.where(tool_call_id: call_ids, result_id: nil)
    return if pending.empty?

    Current.user ||= ct_bot_message.ct_bot_conversation.user
    chat = Catalyst::BotAgent.find(ct_bot_message.ct_bot_conversation_id)
    decision = (confirmation? && !approved?) ? :decline : :approve
    pending.each { |call| chat.public_send(decision, call.tool_call_id) }
    chat.run_tools
  rescue => e
    Rails.logger.warn("Catalyst::BotArtifact##{id} could not settle tool calls #{call_ids}: #{e.class} - #{e.message}")
  end

  def assign_question_ids
    questions.each { |question| question["id"] = SecureRandom.uuid }
  end

  def questions_valid
    return errors.add(:payload, "must include questions") if questions.blank?

    errors.add(:payload, "must give every question a text") if questions.any? { |question| question["question"].blank? }
    errors.add(:payload, "must give every question a type from QUESTION_TYPES") unless questions.all? do |question|
      QUESTION_TYPES.key?(question["type"])
    end
    errors.add(:payload, "must give every question a boolean is_required") unless questions.all? do |question|
      question["is_required"].nil? || question["is_required"].in?([true, false])
    end
  end

  def tool_calls_present
    errors.add(:payload, "must include tool calls") if tool_calls.blank?
  end
end
